const std = @import("std");

const Response = struct {
    ok: bool,
    recording: bool = false,
    playing: bool = false,
    text: []const u8 = "",
    @"error": []const u8 = "",
};

const AsrResponse = struct {
    text: []const u8,
    duration_ms: ?u64 = null,
};

const State = struct {
    allocator: std.mem.Allocator,
    child: ?std.process.Child = null,
    recording: bool = false,
    busy: bool = false,
    play_child: ?std.process.Child = null,
    playing: bool = false,
};

fn runCommand(allocator: std.mem.Allocator, argv: []const []const u8) bool {
    const result = std.process.Child.run(.{
        .allocator = allocator,
        .argv = argv,
        .max_output_bytes = 4096,
    }) catch return false;
    defer allocator.free(result.stdout);
    defer allocator.free(result.stderr);
    return switch (result.term) {
        .Exited => |code| code == 0,
        else => false,
    };
}

fn setMic(allocator: std.mem.Allocator, value: []const u8) bool {
    return runCommand(allocator, &.{
        "/usr/bin/amixer", "-c", "0", "sset", "Capture MIC Path", value,
    });
}

fn audioOn(allocator: std.mem.Allocator) bool {
    var ok = runCommand(allocator, &.{
        "/usr/bin/amixer", "-c", "0", "sset", "Playback Path", "SPK",
    });
    ok = runCommand(allocator, &.{
        "/usr/bin/amixer", "-c", "0", "sset", "TFA Profile", "music",
    }) and ok;
    ok = runCommand(allocator, &.{
        "/usr/bin/amixer", "-c", "0", "sset", "TFA Stop", "off",
    }) and ok;
    return ok;
}

fn audioOff(allocator: std.mem.Allocator) bool {
    return runCommand(allocator, &.{
        "/usr/bin/amixer", "-c", "0", "sset", "Playback Path", "OFF",
    });
}

fn sendResponse(conn: std.net.Server.Connection, allocator: std.mem.Allocator, response: Response) void {
    var body = std.ArrayList(u8).init(allocator);
    defer body.deinit();
    std.json.stringify(response, .{}, body.writer()) catch return;

    var header_buf: [256]u8 = undefined;
    const header = std.fmt.bufPrint(
        &header_buf,
        "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {d}\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n",
        .{body.items.len},
    ) catch return;
    conn.stream.writeAll(header) catch return;
    conn.stream.writeAll(body.items) catch return;
}

fn startRecording(state: *State) Response {
    if (state.recording or state.child != null)
        return .{ .ok = false, .@"error" = "正在录音" };
    if (state.busy)
        return .{ .ok = false, .@"error" = "正在识别，请稍候" };

    // Stop any TTS playback so the microphone does not record the assistant's own voice.
    if (state.playing or state.play_child != null)
        stopPlayback(state);

    if (!setMic(state.allocator, "Main Mic"))
        return .{ .ok = false, .@"error" = "无法打开麦克风" };

    std.fs.cwd().deleteFile("/tmp/f6_voice.wav") catch {};

    const argv = [_][]const u8{
        "/usr/bin/arecord", "-D", "plughw:0,0",
        "-f", "S16_LE", "-r", "16000", "-c", "1",
        "-d", "30", "-t", "wav", "/tmp/f6_voice.wav",
    };
    var child = std.process.Child.init(argv[0..], state.allocator);
    child.stdin_behavior = .Ignore;
    child.stdout_behavior = .Ignore;
    child.stderr_behavior = .Ignore;
    child.spawn() catch {
        _ = setMic(state.allocator, "MIC OFF");
        return .{ .ok = false, .@"error" = "无法启动录音" };
    };

    state.child = child;
    state.recording = true;
    std.debug.print("voice: recording started\n", .{});
    return .{ .ok = true, .recording = true };
}

fn stopRecording(state: *State) Response {
    if (!state.recording and state.child == null)
        return .{ .ok = false, .@"error" = "当前没有录音" };
    if (state.busy)
        return .{ .ok = false, .@"error" = "正在识别，请稍候" };

    state.busy = true;
    defer state.busy = false;

    if (state.child) |*child| {
        std.posix.kill(child.id, std.posix.SIG.INT) catch {};
        _ = child.wait() catch {};
        state.child = null;
    }
    state.recording = false;
    _ = setMic(state.allocator, "MIC OFF");

    const wav = std.fs.cwd().readFileAlloc(state.allocator, "/tmp/f6_voice.wav", 8 * 1024 * 1024) catch {
        return .{ .ok = false, .@"error" = "没有录到声音" };
    };
    defer state.allocator.free(wav);

    if (wav.len <= 44)
        return .{ .ok = false, .@"error" = "录音太短" };

    const key_raw = std.fs.cwd().readFileAlloc(state.allocator, "/userdata/f6app/deepseek_key", 4096) catch {
        return .{ .ok = false, .@"error" = "未配置 API Key" };
    };
    defer state.allocator.free(key_raw);
    const key = std.mem.trim(u8, key_raw, " \r\n\t");
    const auth = std.fmt.allocPrint(state.allocator, "Bearer {s}", .{key}) catch {
        return .{ .ok = false, .@"error" = "内存不足" };
    };
    defer state.allocator.free(auth);

    const boundary = "----F6VoiceBoundary";
    var body = std.ArrayList(u8).init(state.allocator);
    defer body.deinit();
    {
        const w = body.writer();
        w.print("--{s}\r\n", .{boundary}) catch return .{ .ok = false, .@"error" = "内存不足" };
        w.writeAll("Content-Disposition: form-data; name=\"file\"; filename=\"voice.wav\"\r\n") catch return .{ .ok = false, .@"error" = "内存不足" };
        w.writeAll("Content-Type: audio/wav\r\n\r\n") catch return .{ .ok = false, .@"error" = "内存不足" };
        w.writeAll(wav) catch return .{ .ok = false, .@"error" = "内存不足" };
        w.print("\r\n--{s}--\r\n", .{boundary}) catch return .{ .ok = false, .@"error" = "内存不足" };
    }

    const content_type = std.fmt.allocPrint(state.allocator, "multipart/form-data; boundary={s}", .{boundary}) catch {
        return .{ .ok = false, .@"error" = "内存不足" };
    };
    defer state.allocator.free(content_type);

    var client = std.http.Client{ .allocator = state.allocator };
    defer client.deinit();

    var resp = std.ArrayList(u8).init(state.allocator);
    defer resp.deinit();

    const res = client.fetch(.{
        .location = .{ .url = "https://api.deepseek.com/v1/tools/asr" },
        .method = .POST,
        .payload = body.items,
        .headers = .{
            .authorization = .{ .override = auth },
            .content_type = .{ .override = content_type },
        },
        .response_storage = .{ .dynamic = &resp },
    }) catch |err| {
        std.debug.print("voice: asr request failed: {s}\n", .{@errorName(err)});
        return .{ .ok = false, .@"error" = "网络错误，请检查 WiFi" };
    };

    if (@intFromEnum(res.status) != 200) {
        std.debug.print("voice: asr status={d} body={s}\n", .{ @intFromEnum(res.status), resp.items });
        return .{ .ok = false, .@"error" = "语音识别请求失败" };
    }

    var parsed = std.json.parseFromSlice(AsrResponse, state.allocator, resp.items, .{ .ignore_unknown_fields = true }) catch |err| {
        std.debug.print("voice: asr json failed: {s}\n", .{@errorName(err)});
        return .{ .ok = false, .@"error" = "语音识别结果无法解析" };
    };
    defer parsed.deinit();

    const text = state.allocator.dupe(u8, parsed.value.text) catch |err| {
        std.debug.print("voice: text dupe failed: {s}\n", .{@errorName(err)});
        return .{ .ok = false, .@"error" = "内存不足" };
    };
    std.debug.print("voice: ok text_len={d}\n", .{text.len});
    return .{ .ok = true, .text = text, .@"error" = "" };
}

fn stopPlayback(state: *State) void {
    if (state.play_child) |*child| {
        std.posix.kill(child.id, std.posix.SIG.TERM) catch {};
        _ = child.wait() catch {};
        state.play_child = null;
    }
    state.playing = false;
    std.fs.cwd().deleteFile("/tmp/f6_speech.mp3") catch {};
}

fn reapPlayback(state: *State) void {
    if (state.play_child) |*child| {
        const res = std.posix.waitpid(child.id, std.posix.W.NOHANG);
        if (res.pid != 0) {
            state.play_child = null;
            state.playing = false;
            std.fs.cwd().deleteFile("/tmp/f6_speech.mp3") catch {};
        }
    }
}

fn hexVal(c: u8) ?u4 {
    return switch (c) {
        '0'...'9' => @intCast(c - '0'),
        'a'...'f' => @intCast(c - 'a' + 10),
        'A'...'F' => @intCast(c - 'A' + 10),
        else => null,
    };
}

fn urlDecode(allocator: std.mem.Allocator, s: []const u8) ?[]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    var i: usize = 0;
    while (i < s.len) {
        if (s[i] == '+') {
            out.append(' ') catch return null;
            i += 1;
        } else if (s[i] == '%' and i + 2 < s.len) {
            const hi = hexVal(s[i + 1]) orelse return null;
            const lo = hexVal(s[i + 2]) orelse return null;
            out.append(@as(u8, hi) * 16 + @as(u8, lo)) catch return null;
            i += 3;
        } else {
            out.append(s[i]) catch return null;
            i += 1;
        }
    }
    return out.toOwnedSlice() catch null;
}

fn percentEncode(allocator: std.mem.Allocator, s: []const u8) ?[]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    const hex = "0123456789ABCDEF";
    for (s) |c| {
        if ((c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z') or (c >= '0' and c <= '9') or c == '-' or c == '_' or c == '.' or c == '~') {
            out.append(c) catch return null;
        } else {
            out.append('%') catch return null;
            out.append(hex[c >> 4]) catch return null;
            out.append(hex[c & 0x0F]) catch return null;
        }
    }
    return out.toOwnedSlice() catch null;
}

const SpeakQuery = struct {
    text: []const u8,
    lang: []const u8,
};

fn parseSpeakQuery(allocator: std.mem.Allocator, q: []const u8) ?SpeakQuery {
    var text: []const u8 = "";
    var lang: []const u8 = "zh";
    var it = std.mem.splitScalar(u8, q, '&');
    while (it.next()) |pair| {
        const eq = std.mem.indexOfScalar(u8, pair, '=') orelse continue;
        const k = pair[0..eq];
        const decoded = urlDecode(allocator, pair[eq + 1 ..]) orelse return null;
        defer allocator.free(decoded);
        if (std.mem.eql(u8, k, "text")) {
            text = allocator.dupe(u8, decoded) catch return null;
        } else if (std.mem.eql(u8, k, "lang")) {
            lang = allocator.dupe(u8, decoded) catch return null;
        }
    }
    if (text.len == 0) return null;
    return .{ .text = text, .lang = lang };
}

fn fetchViaWget(allocator: std.mem.Allocator, url: []const u8, out_path: []const u8) bool {
    std.fs.cwd().deleteFile(out_path) catch {};
    const result = std.process.Child.run(.{
        .allocator = allocator,
        .argv = &.{
            "/usr/bin/wget", "-q", "-T", "12",
            "-U", "Mozilla/5.0 (Linux; F6)",
            "-O", out_path, url,
        },
        .max_output_bytes = 4096,
    }) catch return false;
    defer allocator.free(result.stdout);
    defer allocator.free(result.stderr);
    const ok = switch (result.term) {
        .Exited => |code| code == 0,
        else => false,
    };
    if (!ok) return false;
    const st = std.fs.cwd().statFile(out_path) catch return false;
    return st.size > 200;
}

fn readHead(path: []const u8, buf: []u8) []const u8 {
    const f = std.fs.cwd().openFile(path, .{}) catch return "";
    defer f.close();
    const n = f.readAll(buf) catch return "";
    return buf[0..n];
}

fn handleSpeak(state: *State, conn: std.net.Server.Connection, allocator: std.mem.Allocator, q: []const u8) void {
    reapPlayback(state);
    const parsed = parseSpeakQuery(allocator, q) orelse {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "缺少朗读内容" });
        return;
    };
    defer allocator.free(parsed.text);
    defer allocator.free(parsed.lang);

    // Cut off any previous speech immediately.
    stopPlayback(state);

    if (!audioOn(allocator)) {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "无法打开扬声器" });
        return;
    }

    const enc = percentEncode(allocator, parsed.text) orelse {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "内存不足" });
        return;
    };
    defer allocator.free(enc);
    // Baidu's gettts is reachable over plain HTTP on this device (the HTTPS host fails
    // Zig's TLS handshake). Youdao is kept as a fallback for short texts.
    const lan = if (std.mem.eql(u8, parsed.lang, "en")) "en" else "zh";
    const baidu_url = std.fmt.allocPrint(allocator, "http://fanyi.baidu.com/gettts?lan={s}&text={s}&spd=5&source=web", .{ lan, enc }) catch {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "内存不足" });
        return;
    };
    defer allocator.free(baidu_url);
    const youdao_url = std.fmt.allocPrint(allocator, "https://dict.youdao.com/dictvoice?audio={s}&le=zh", .{enc}) catch {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "内存不足" });
        return;
    };
    defer allocator.free(youdao_url);

    var resp = std.ArrayList(u8).init(allocator);
    defer resp.deinit();
    var got_audio = false;
    var http_status: u32 = 0;

    var client1 = std.http.Client{ .allocator = allocator };
    defer client1.deinit();
    if (client1.fetch(.{
        .location = .{ .url = baidu_url },
        .method = .GET,
        .headers = .{ .user_agent = .{ .override = "Mozilla/5.0 (Linux; F6)" } },
        .response_storage = .{ .dynamic = &resp },
    })) |res| {
        http_status = @intFromEnum(res.status);
        got_audio = http_status == 200 and resp.items.len > 200 and resp.items[0] == 0xFF;
    } else |err| {
        std.debug.print("voice: speak baidu fetch failed {s}\n", .{@errorName(err)});
    }

    if (!got_audio) {
        resp.clearRetainingCapacity();
        var client2 = std.http.Client{ .allocator = allocator };
        defer client2.deinit();
        if (client2.fetch(.{
            .location = .{ .url = youdao_url },
            .method = .GET,
            .headers = .{ .user_agent = .{ .override = "Mozilla/5.0 (Linux; F6)" } },
            .response_storage = .{ .dynamic = &resp },
        })) |res2| {
            http_status = @intFromEnum(res2.status);
            got_audio = http_status == 200 and resp.items.len > 200 and resp.items[0] == 0xFF;
        } else |err| {
            std.debug.print("voice: speak youdao fetch failed {s}\n", .{@errorName(err)});
        }
    }

    const isMp3 = resp.items.len >= 4 and (std.mem.startsWith(u8, resp.items, "ID3") or resp.items[0] == 0xFF);
    if (!got_audio or !isMp3) {
        // Zig's TLS fails on Baidu's HTTPS endpoint on this device, while BusyBox wget
        // reaches the plain-HTTP gettts successfully; fall back to wget as last resort.
        std.debug.print("voice: speak direct failed (status={d} len={d}), trying wget\n", .{ http_status, resp.items.len });
        const got_wget = fetchViaWget(allocator, baidu_url, "/tmp/f6_speech.mp3") or
            fetchViaWget(allocator, youdao_url, "/tmp/f6_speech.mp3");
        if (!got_wget) {
            sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "语音合成失败" });
            return;
        }
        var head_buf: [4]u8 = undefined;
        const head = readHead("/tmp/f6_speech.mp3", &head_buf);
        if (head.len < 2 or (head[0] != 0xFF and !std.mem.startsWith(u8, head, "ID3"))) {
            std.fs.cwd().deleteFile("/tmp/f6_speech.mp3") catch {};
            sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "语音合成失败" });
            return;
        }
    } else {
        const f = std.fs.cwd().createFile("/tmp/f6_speech.mp3", .{ .truncate = true }) catch {
            sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "无法保存语音" });
            return;
        };
        f.writeAll(resp.items) catch {
            f.close();
            sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "无法保存语音" });
            return;
        };
        f.close();
    }

    const argv = [_][]const u8{
        "/usr/bin/gst-launch-1.0", "-q", "playbin", "uri=file:///tmp/f6_speech.mp3",
    };
    var child = std.process.Child.init(argv[0..], state.allocator);
    child.stdin_behavior = .Ignore;
    child.stdout_behavior = .Ignore;
    child.stderr_behavior = .Ignore;
    child.spawn() catch {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "无法播放语音" });
        return;
    };
    state.play_child = child;
    state.playing = true;
    sendResponse(conn, state.allocator, .{ .ok = true });
}

fn handleSpeakStop(state: *State, conn: std.net.Server.Connection) void {
    stopPlayback(state);
    sendResponse(conn, state.allocator, .{ .ok = true });
}

fn handleSpeakStatus(state: *State, conn: std.net.Server.Connection) void {
    reapPlayback(state);
    sendResponse(conn, state.allocator, .{ .ok = true, .playing = state.playing });
}

fn cancelRecording(state: *State) Response {
    if (state.child) |*child| {
        std.posix.kill(child.id, std.posix.SIG.INT) catch {};
        _ = child.wait() catch {};
        state.child = null;
    }
    state.recording = false;
    _ = setMic(state.allocator, "MIC OFF");
    std.fs.cwd().deleteFile("/tmp/f6_voice.wav") catch {};
    return .{ .ok = true };
}

fn handleStart(state: *State, conn: std.net.Server.Connection) void {
    const response = startRecording(state);
    sendResponse(conn, state.allocator, response);
}

fn handleStop(state: *State, conn: std.net.Server.Connection) void {
    const response = stopRecording(state);
    sendResponse(conn, state.allocator, response);
    // stopRecording allocates the text; sendResponse has copied it into JSON.
    if (response.text.len > 0)
        state.allocator.free(@constCast(response.text));
}

fn handleStatus(state: *State, conn: std.net.Server.Connection) void {
    sendResponse(conn, state.allocator, .{ .ok = true, .recording = state.recording });
}

fn handleCancel(state: *State, conn: std.net.Server.Connection) void {
    const response = cancelRecording(state);
    sendResponse(conn, state.allocator, response);
}

fn handleConnection(state: *State, conn: std.net.Server.Connection) void {
    var buf: [4096]u8 = undefined;
    var total: usize = 0;
    while (total < buf.len) {
        const n = conn.stream.read(buf[total..]) catch return;
        if (n == 0)
            break;
        total += n;
        if (std.mem.indexOf(u8, buf[0..total], "\r\n\r\n") != null)
            break;
    }
    if (total == 0)
        return;

    const line_end = std.mem.indexOf(u8, buf[0..total], "\r\n") orelse total;
    const line = buf[0..line_end];
    var parts = std.mem.tokenizeScalar(u8, line, ' ');
    _ = parts.next() orelse return;
    const path_full = parts.next() orelse return;
    const q = std.mem.indexOfScalar(u8, path_full, '?') orelse path_full.len;
    const path = path_full[0..q];
    const query_str = if (q < path_full.len) path_full[q + 1 ..] else "";

    if (std.mem.eql(u8, path, "/start")) {
        handleStart(state, conn);
    } else if (std.mem.eql(u8, path, "/stop")) {
        handleStop(state, conn);
    } else if (std.mem.eql(u8, path, "/status")) {
        handleStatus(state, conn);
    } else if (std.mem.eql(u8, path, "/cancel")) {
        handleCancel(state, conn);
    } else if (std.mem.eql(u8, path, "/ping")) {
        sendResponse(conn, state.allocator, .{ .ok = true });
    } else if (std.mem.eql(u8, path, "/audio/on")) {
        const ok = audioOn(state.allocator);
        sendResponse(conn, state.allocator, .{ .ok = ok, .@"error" = if (ok) "" else "无法打开扬声器" });
    } else if (std.mem.eql(u8, path, "/audio/off")) {
        const ok = audioOff(state.allocator);
        sendResponse(conn, state.allocator, .{ .ok = ok, .@"error" = if (ok) "" else "无法关闭扬声器" });
    } else if (std.mem.eql(u8, path, "/speak")) {
        handleSpeak(state, conn, state.allocator, query_str);
    } else if (std.mem.eql(u8, path, "/speak/stop")) {
        handleSpeakStop(state, conn);
    } else if (std.mem.eql(u8, path, "/speak/status")) {
        handleSpeakStatus(state, conn);
    } else {
        sendResponse(conn, state.allocator, .{ .ok = false, .@"error" = "not found" });
    }
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    var state = State{ .allocator = allocator };

    const address = try std.net.Address.parseIp4("127.0.0.1", 8765);
    var server = try address.listen(.{ .reuse_address = true });
    defer server.deinit();

    std.debug.print("voice_server listening on 127.0.0.1:8765\n", .{});

    while (true) {
        const conn = server.accept() catch |err| {
            std.debug.print("voice: accept failed: {s}\n", .{@errorName(err)});
            continue;
        };
        handleConnection(&state, conn);
        conn.stream.close();
    }
}
