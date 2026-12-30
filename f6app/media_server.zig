const std = @import("std");

const UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36";
const NET_REFERER = "https://music.163.com/";
const BILI_REFERER = "https://www.bilibili.com/";
const NE_COOKIE_FILE = "/userdata/f6app/netease_cookies.txt";
const BILI_COOKIE_FILE = "/userdata/f6app/bili_cookies.txt";
const HIDE_MEDIA_FILE = "/userdata/f6app/hide_media_pages";
const BILI_VIDEO_PATH = "/userdata/f6app/cache/bili_video.mp4";
const SCAN_CACHE_DIR = "/userdata/f6app/cache";
const CAMERA_LED = "/sys/class/leds/camera-led/brightness";
const CAMERA_LED_BRIGHTNESS = "128";
const MAX_VIDEO_BYTES = 80 * 1024 * 1024;
const DM_IMG_STR = "WVI3fCpGP3pkCjUvflBuWFwMe1pbTV1hIk8pInJxIl";
const DM_COVER_IMG_STR = "J0dYUUUobCJZPGtPZGZwV2xxCWRNXgxkcXpWM2FPYk41JHk2IzJUdS8xZ2w2WWwjVSRzXyk0ClE9altqJGVcSg";
const DM_IMG_INTER = "{\"ds\":[],\"wh\":[6093,6631,31],\"of\":[430,760,380]}";

const CookieJar = struct {
    allocator: std.mem.Allocator,
    map: std.StringHashMap([]const u8),

    fn init(allocator: std.mem.Allocator) CookieJar {
        return .{ .allocator = allocator, .map = std.StringHashMap([]const u8).init(allocator) };
    }

    fn deinit(self: *CookieJar) void {
        var it = self.map.iterator();
        while (it.next()) |e| {
            self.allocator.free(e.key_ptr.*);
            self.allocator.free(e.value_ptr.*);
        }
        self.map.deinit();
    }

    fn clear(self: *CookieJar) void {
        var it = self.map.iterator();
        while (it.next()) |e| {
            self.allocator.free(e.key_ptr.*);
            self.allocator.free(e.value_ptr.*);
        }
        self.map.clearRetainingCapacity();
    }

    fn get(self: *CookieJar, name: []const u8) ?[]const u8 {
        return self.map.get(name);
    }

    fn set(self: *CookieJar, name: []const u8, value: []const u8) !void {
        if (self.map.getKey(name)) |k| {
            const v = try self.allocator.dupe(u8, value);
            const old = self.map.get(k).?;
            self.allocator.free(old);
            self.map.put(k, v) catch {
                self.allocator.free(v);
                return error.OutOfMemory;
            };
        } else {
            const k = try self.allocator.dupe(u8, name);
            errdefer self.allocator.free(k);
            const v = try self.allocator.dupe(u8, value);
            errdefer self.allocator.free(v);
            try self.map.put(k, v);
        }
    }

    fn load(self: *CookieJar, path: []const u8) void {
        const data = std.fs.cwd().readFileAlloc(self.allocator, path, 1024 * 1024) catch return;
        defer self.allocator.free(data);
        var lines = std.mem.splitScalar(u8, data, '\n');
        while (lines.next()) |raw| {
            const line = std.mem.trim(u8, raw, " \r\n\t");
            if (line.len == 0) continue;
            const eq = std.mem.indexOfScalar(u8, line, '=') orelse continue;
            const name = std.mem.trim(u8, line[0..eq], " \t");
            const value = std.mem.trim(u8, line[eq + 1 ..], " \t");
            if (name.len == 0) continue;
            self.set(name, value) catch {};
        }
    }

    fn save(self: *CookieJar, path: []const u8) void {
        var file = std.fs.cwd().createFile(path, .{ .truncate = true, .mode = 0o600 }) catch |err| {
            std.debug.print("media: cookie save open failed {s}: {s}\n", .{ path, @errorName(err) });
            return;
        };
        defer file.close();
        var it = self.map.iterator();
        while (it.next()) |e| {
            file.writer().print("{s}={s}\n", .{ e.key_ptr.*, e.value_ptr.* }) catch {};
        }
    }

    fn deleteFile(self: *CookieJar, path: []const u8) void {
        _ = self;
        std.fs.cwd().deleteFile(path) catch {};
    }

    fn cookieHeader(self: *CookieJar, allocator: std.mem.Allocator) !?[]u8 {
        if (self.map.count() == 0) return null;
        var out = std.ArrayList(u8).init(allocator);
        errdefer out.deinit();
        var it = self.map.iterator();
        var first = true;
        while (it.next()) |e| {
            if (!first) try out.appendSlice("; ");
            first = false;
            try out.appendSlice(e.key_ptr.*);
            try out.append('=');
            try out.appendSlice(e.value_ptr.*);
        }
        if (out.items.len == 0) {
            out.deinit();
            return null;
        }
        return try out.toOwnedSlice();
    }

    fn mergeSetCookie(self: *CookieJar, raw_headers: []const u8) void {
        var lines = std.mem.splitScalar(u8, raw_headers, '\n');
        while (lines.next()) |raw_line| {
            const line = std.mem.trim(u8, raw_line, " \r\t");
            if (line.len < 12) continue;
            if (!std.ascii.eqlIgnoreCase(line[0..11], "set-cookie:")) continue;
            var value = std.mem.trim(u8, line[11..], " \t");
            const semi = std.mem.indexOfScalar(u8, value, ';') orelse value.len;
            value = std.mem.trim(u8, value[0..semi], " \t");
            const eq = std.mem.indexOfScalar(u8, value, '=') orelse continue;
            const name = std.mem.trim(u8, value[0..eq], " \t");
            const cval = std.mem.trim(u8, value[eq + 1 ..], " \t");
            if (name.len == 0) continue;
            self.set(name, cval) catch {};
        }
    }

    fn mergeCookieString(self: *CookieJar, raw: []const u8) void {
        var parts = std.mem.splitScalar(u8, raw, ';');
        while (parts.next()) |raw_part| {
            const part = std.mem.trim(u8, raw_part, " \r\n\t");
            const eq = std.mem.indexOfScalar(u8, part, '=') orelse continue;
            const name = std.mem.trim(u8, part[0..eq], " \t");
            const cval = std.mem.trim(u8, part[eq + 1 ..], " \t");
            if (name.len == 0 or cval.len == 0) continue;
            self.set(name, cval) catch {};
        }
    }

    fn mergeUrlCookies(self: *CookieJar, allocator: std.mem.Allocator, url: []const u8) void {
        const qpos = std.mem.indexOfScalar(u8, url, '?') orelse return;
        var pairs = std.mem.splitScalar(u8, url[qpos + 1 ..], '&');
        while (pairs.next()) |pair| {
            const eq = std.mem.indexOfScalar(u8, pair, '=') orelse continue;
            const name = urlDecode(allocator, pair[0..eq]) catch continue;
            defer allocator.free(name);
            const value = urlDecode(allocator, pair[eq + 1 ..]) catch continue;
            defer allocator.free(value);
            if (self.get(name) != null)
                continue;
            if (std.mem.eql(u8, name, "SESSDATA") or
                std.mem.eql(u8, name, "bili_jct") or
                std.mem.eql(u8, name, "DedeUserID") or
                std.mem.eql(u8, name, "DedeUserID__ckMd5") or
                std.mem.eql(u8, name, "sid") or
                std.mem.eql(u8, name, "buvid3") or
                std.mem.eql(u8, name, "buvid4"))
            {
                self.set(name, value) catch {};
            }
        }
    }
};

const State = struct {
    allocator: std.mem.Allocator,
    ne: CookieJar,
    bili: CookieJar,
    ne_logged_in: bool = false,
    ne_nickname: ?[]u8 = null,
    ne_chain_id: ?[]u8 = null,
    bili_logged_in: bool = false,
    bili_uname: ?[]u8 = null,
    bili_mid: ?[]u8 = null,
    bili_wbi_img: ?[]u8 = null,
    bili_wbi_sub: ?[]u8 = null,
    video_child: ?std.process.Child = null,
    video_paused: bool = false,
    video_cmd: ?[]u8 = null,
    video_argv: ?[][]const u8 = null,
};

// ---------- JSON response structs ----------

const NeArtist = struct { name: ?[]const u8 = null };
const NeAlbum = struct { name: ?[]const u8 = null, picUrl: ?[]const u8 = null };
const NeSong = struct {
    id: i64,
    name: ?[]const u8 = null,
    artists: ?[]const NeArtist = null,
    album: ?NeAlbum = null,
    duration: ?i64 = null,
    ar: ?[]const NeArtist = null,
    al: ?NeAlbum = null,
};
const NeSearchData = struct { songs: ?[]const NeSong = null };
const NeSearchResp = struct { code: ?i64 = null, result: ?NeSearchData = null, message: ?[]const u8 = null };

const NeUrlItem = struct { url: ?[]const u8 = null, br: ?i64 = null, size: ?i64 = null, code: ?i64 = null };
const NeUrlResp = struct { code: ?i64 = null, data: ?[]const NeUrlItem = null, message: ?[]const u8 = null };

const NeQrStart = struct { code: ?i64 = null, unikey: ?[]const u8 = null, message: ?[]const u8 = null };
const NeQrCheck = struct { code: ?i64 = null, message: ?[]const u8 = null, cookie: ?[]const u8 = null };
const NeProfile = struct { nickname: ?[]const u8 = null, userId: ?i64 = null };
const NeAccountResp = struct { code: ?i64 = null, profile: ?NeProfile = null };

const BiliWbiImg = struct { img_url: ?[]const u8 = null, sub_url: ?[]const u8 = null };
const BiliNavData = struct { isLogin: ?bool = null, uname: ?[]const u8 = null, mid: ?i64 = null, wbi_img: ?BiliWbiImg = null };
const BiliNavResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliNavData = null };

const BiliQrData = struct { url: ?[]const u8 = null, qrcode_key: ?[]const u8 = null };
const BiliQrResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliQrData = null };
const BiliQrPollData = struct { code: ?i64 = null, message: ?[]const u8 = null, url: ?[]const u8 = null, refresh_token: ?[]const u8 = null };
const BiliQrPollResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliQrPollData = null };

const BiliSearchVideo = struct {
    bvid: ?[]const u8 = null,
    title: ?[]const u8 = null,
    author: ?[]const u8 = null,
    duration: ?[]const u8 = null,
    length: ?[]const u8 = null,
    pic: ?[]const u8 = null,
};
const BiliSearchData = struct { result: ?[]const BiliSearchVideo = null, numResults: ?i64 = null, numPages: ?i64 = null };
const BiliSearchResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliSearchData = null };

const BiliUser = struct {
    mid: ?i64 = null,
    uname: ?[]const u8 = null,
    usign: ?[]const u8 = null,
    fans: ?i64 = null,
    videos: ?i64 = null,
    upic: ?[]const u8 = null,
};
const BiliUserSearchData = struct { result: ?[]const BiliUser = null, numResults: ?i64 = null, numPages: ?i64 = null };
const BiliUserSearchResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliUserSearchData = null };

const BiliSpacePage = struct { pn: ?i64 = null, ps: ?i64 = null, count: ?i64 = null };
const BiliSpaceList = struct { vlist: ?[]const BiliSearchVideo = null };
const BiliSpaceData = struct { page: ?BiliSpacePage = null, list: ?BiliSpaceList = null };
const BiliSpaceResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliSpaceData = null };

const BiliOwner = struct { name: ?[]const u8 = null };
const BiliViewData = struct { title: ?[]const u8 = null, desc: ?[]const u8 = null, owner: ?BiliOwner = null, cid: ?i64 = null, duration: ?i64 = null };
const BiliViewResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliViewData = null };

const BiliDurl = struct { url: ?[]const u8 = null, size: ?i64 = null, length: ?i64 = null };
const BiliPlayData = struct { durl: ?[]const BiliDurl = null, quality: ?i64 = null, format: ?[]const u8 = null, timelength: ?i64 = null };
const BiliPlayResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliPlayData = null };

const BiliFingerData = struct { b_3: ?[]const u8 = null, b_4: ?[]const u8 = null };
const BiliFingerResp = struct { code: ?i64 = null, message: ?[]const u8 = null, data: ?BiliFingerData = null };

const HttpResult = struct {
    status: u16,
    body: []u8,
    headers: []u8,
};

// ---------- utilities ----------

fn replaceOwned(allocator: std.mem.Allocator, dest: *?[]u8, value: ?[]const u8) !void {
    if (dest.*) |old| {
        allocator.free(old);
        dest.* = null;
    }
    if (value) |v| {
        dest.* = try allocator.dupe(u8, v);
    }
}

fn hexVal(c: u8) ?u8 {
    return switch (c) {
        '0'...'9' => c - '0',
        'a'...'f' => c - 'a' + 10,
        'A'...'F' => c - 'A' + 10,
        else => null,
    };
}

fn urlDecode(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    var i: usize = 0;
    while (i < s.len) {
        const c = s[i];
        if (c == '%' and i + 2 < s.len) {
            const hi = hexVal(s[i + 1]);
            const lo = hexVal(s[i + 2]);
            if (hi != null and lo != null) {
                try out.append((hi.? << 4) | lo.?);
                i += 3;
                continue;
            }
        }
        if (c == '+') {
            try out.append(' ');
            i += 1;
        } else {
            try out.append(c);
            i += 1;
        }
    }
    return try out.toOwnedSlice();
}

fn isUnreserved(c: u8) bool {
    return (c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9') or c == '-' or c == '_' or c == '.' or c == '~';
}

fn percentEncode(allocator: std.mem.Allocator, s: []const u8, filter_wbi: bool) ![]u8 {
    const hex = "0123456789ABCDEF";
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    for (s) |c| {
        if (filter_wbi and (c == '!' or c == '\'' or c == '(' or c == ')' or c == '*')) continue;
        if (isUnreserved(c)) {
            try out.append(c);
        } else {
            try out.append('%');
            try out.append(hex[c >> 4]);
            try out.append(hex[c & 0xf]);
        }
    }
    return try out.toOwnedSlice();
}

fn writeJsonStr(w: anytype, s: []const u8) !void {
    try std.json.stringify(s, .{}, w);
}

fn parseQuery(allocator: std.mem.Allocator, query: []const u8) !std.StringHashMap([]const u8) {
    var map = std.StringHashMap([]const u8).init(allocator);
    var it = std.mem.splitScalar(u8, query, '&');
    while (it.next()) |pair| {
        if (pair.len == 0) continue;
        const eq = std.mem.indexOfScalar(u8, pair, '=') orelse continue;
        const key = try urlDecode(allocator, pair[0..eq]);
        const val = try urlDecode(allocator, pair[eq + 1 ..]);
        try map.put(key, val);
    }
    return map;
}

fn sanitizeLabel(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    var i: usize = 0;
    while (i < s.len) {
        const len = std.unicode.utf8ByteSequenceLength(s[i]) catch {
            i += 1;
            continue;
        };
        if (i + len > s.len) break;
        const cp = std.unicode.utf8Decode(s[i .. i + len]) catch {
            i += 1;
            continue;
        };
        if (cp <= 0xFFFF and cp != 0xFEFF and cp != 0xFFFD)
            try out.appendSlice(s[i .. i + len]);
        i += len;
    }
    return try out.toOwnedSlice();
}

fn stripTags(allocator: std.mem.Allocator, input: []const u8) ![]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    var in_tag = false;
    var i: usize = 0;
    while (i < input.len) {
        const c = input[i];
        if (c == '<') {
            in_tag = true;
            i += 1;
            continue;
        }
        if (c == '>') {
            in_tag = false;
            i += 1;
            continue;
        }
        if (in_tag) {
            i += 1;
            continue;
        }
        if (c == '&') {
            const rest = input[i..];
            if (std.mem.startsWith(u8, rest, "&amp;")) {
                try out.append('&');
                i += 5;
                continue;
            } else if (std.mem.startsWith(u8, rest, "&quot;")) {
                try out.append('"');
                i += 6;
                continue;
            } else if (std.mem.startsWith(u8, rest, "&#39;")) {
                try out.append('\'');
                i += 5;
                continue;
            } else if (std.mem.startsWith(u8, rest, "&lt;")) {
                try out.append('<');
                i += 4;
                continue;
            } else if (std.mem.startsWith(u8, rest, "&gt;")) {
                try out.append('>');
                i += 4;
                continue;
            } else if (std.mem.startsWith(u8, rest, "&nbsp;")) {
                try out.append(' ');
                i += 6;
                continue;
            }
        }
        try out.append(c);
        i += 1;
    }
    return try sanitizeLabel(allocator, out.items);
}

fn errBody(allocator: std.mem.Allocator, msg: []const u8) ![]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":false,\"error\":");
    try writeJsonStr(out.writer(), msg);
    try out.append('}');
    return try out.toOwnedSlice();
}

fn httpRequest(
    allocator: std.mem.Allocator,
    method: std.http.Method,
    url: []const u8,
    cookie: ?[]const u8,
    referer: ?[]const u8,
    payload: ?[]const u8,
    content_type: ?[]const u8,
) !HttpResult {
    return httpRequestEx(allocator, method, url, cookie, referer, payload, content_type, null);
}

fn httpRequestEx(
    allocator: std.mem.Allocator,
    method: std.http.Method,
    url: []const u8,
    cookie: ?[]const u8,
    referer: ?[]const u8,
    payload: ?[]const u8,
    content_type: ?[]const u8,
    extra_headers: ?[]const std.http.Header,
) !HttpResult {
    var server_buf: [32 * 1024]u8 = undefined;
    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();
    const uri = try std.Uri.parse(url);
    var hdrs: [6]std.http.Header = undefined;
    var hcount: usize = 0;
    if (referer) |r| {
        hdrs[hcount] = .{ .name = "Referer", .value = r };
        hcount += 1;
    }
    if (cookie) |c| {
        if (c.len > 0) {
            hdrs[hcount] = .{ .name = "Cookie", .value = c };
            hcount += 1;
        }
    }
    if (extra_headers) |xs| {
        for (xs) |x| {
            if (hcount >= hdrs.len) break;
            hdrs[hcount] = x;
            hcount += 1;
        }
    }
    var req = try client.open(method, uri, .{
        .server_header_buffer = &server_buf,
        .headers = .{ .user_agent = .{ .override = UA } },
        .extra_headers = hdrs[0..hcount],
        .keep_alive = false,
        .redirect_behavior = @enumFromInt(3),
    });
    defer req.deinit();
    if (payload) |p| {
        req.transfer_encoding = .{ .content_length = p.len };
        if (content_type) |ct| req.headers.content_type = .{ .override = ct };
    }
    try req.send();
    if (payload) |p| {
        try req.writeAll(p);
        try req.finish();
    }
    try req.wait();
    const raw = try allocator.dupe(u8, req.response.parser.get());
    errdefer allocator.free(raw);
    var body = std.ArrayList(u8).init(allocator);
    errdefer body.deinit();
    try req.reader().readAllArrayList(&body, 8 * 1024 * 1024);
    return .{ .status = @intFromEnum(req.response.status), .body = try body.toOwnedSlice(), .headers = raw };
}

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

fn audioOn(allocator: std.mem.Allocator) bool {
    var ok = runCommand(allocator, &.{ "/usr/bin/amixer", "-c", "0", "sset", "Playback Path", "SPK" });
    ok = runCommand(allocator, &.{ "/usr/bin/amixer", "-c", "0", "sset", "TFA Profile", "music" }) and ok;
    ok = runCommand(allocator, &.{ "/usr/bin/amixer", "-c", "0", "sset", "TFA Stop", "off" }) and ok;
    return ok;
}

fn audioOff(allocator: std.mem.Allocator) bool {
    return runCommand(allocator, &.{ "/usr/bin/amixer", "-c", "0", "sset", "Playback Path", "OFF" });
}

fn readMasterVolume(allocator: std.mem.Allocator) u8 {
    const result = std.process.Child.run(.{
        .allocator = allocator,
        .argv = &.{ "/usr/bin/amixer", "-c", "0", "sget", "MasterC" },
        .max_output_bytes = 8192,
    }) catch return 100;
    defer allocator.free(result.stdout);
    defer allocator.free(result.stderr);
    if (std.mem.indexOf(u8, result.stdout, "Front Left:")) |idx| {
        const rest = result.stdout[idx..];
        if (std.mem.indexOfScalar(u8, rest, '[')) |b| {
            const s = rest[b + 1 ..];
            var end: usize = 0;
            while (end < s.len and s[end] >= '0' and s[end] <= '9') : (end += 1) {}
            if (end > 0)
                return std.fmt.parseInt(u8, s[0..end], 10) catch 100;
        }
    }
    return 100;
}

fn setSystemVolume(allocator: std.mem.Allocator, value: u8) bool {
    var buf: [16]u8 = undefined;
    const pct = std.fmt.bufPrint(&buf, "{d}%", .{value}) catch return false;
    var ok = runCommand(allocator, &.{ "/usr/bin/amixer", "-c", "0", "sset", "MasterC", pct });
    ok = runCommand(allocator, &.{ "/usr/bin/amixer", "-c", "0", "sset", "MasterP", pct }) and ok;
    return ok;
}

fn handleHideMedia(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    _ = state;
    const raw = query.get("value") orelse "0";
    const hide = std.mem.eql(u8, raw, "1") or std.ascii.eqlIgnoreCase(raw, "true");
    const f = std.fs.cwd().createFile(HIDE_MEDIA_FILE, .{ .truncate = true }) catch
        return try errBody(arena, "无法保存设置");
    defer f.close();
    f.writeAll(if (hide) "1" else "0") catch return try errBody(arena, "无法保存设置");
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"hidden\":");
    try out.writer().print("{s}", .{if (hide) "true" else "false"});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleVolume(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    _ = state;
    var value: u8 = undefined;
    if (query.get("value")) |raw| {
        const parsed = std.fmt.parseInt(i32, raw, 10) catch return try errBody(arena, "音量参数无效");
        const clamped: i32 = if (parsed < 0) 0 else if (parsed > 100) 100 else parsed;
        value = @intCast(clamped);
        if (!setSystemVolume(arena, value))
            return try errBody(arena, "音量设置失败");
    } else {
        value = readMasterVolume(arena);
    }
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"volume\":");
    try out.writer().print("{d}", .{value});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn cameraLed(on: bool) void {
    const f = std.fs.cwd().openFile(CAMERA_LED, .{ .mode = .write_only }) catch return;
    defer f.close();
    f.writeAll(if (on) CAMERA_LED_BRIGHTNESS else "0") catch {};
}

fn handleCameraLight(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    _ = state;
    const on = if (query.get("on")) |v| std.mem.eql(u8, v, "1") else false;
    cameraLed(on);
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"on\":");
    try out.writer().print("{s}", .{if (on) "true" else "false"});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn safeRect(rect: ?[]const u8, default_rect: []const u8) []const u8 {
    if (rect) |r| {
        if (r.len > 0 and r.len <= 32 and std.mem.indexOfAny(u8, r, "'\"`$;\\ \n\r\t") == null)
            return r;
    }
    return default_rect;
}

fn rectDims(rect: []const u8) ?[2]u32 {
    var it = std.mem.splitScalar(u8, rect, ',');
    const xs = it.next() orelse return null;
    const ys = it.next() orelse return null;
    const ws = it.next() orelse return null;
    const hs = it.next() orelse return null;
    _ = std.fmt.parseInt(u32, xs, 10) catch return null;
    _ = std.fmt.parseInt(u32, ys, 10) catch return null;
    const w = std.fmt.parseInt(u32, ws, 10) catch return null;
    const h = std.fmt.parseInt(u32, hs, 10) catch return null;
    if (w == 0 or h == 0 or w > 2000 or h > 2000) return null;
    return .{ w, h };
}

fn startCameraPreview(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    stopVideoPipeline(state);
    const rect = safeRect(query.get("rect"), "0,320,480,640");
    const dims = rectDims(rect) orelse [2]u32{ 480, 640 };
    const cmd = std.fmt.allocPrint(
        state.allocator,
        "exec /usr/bin/gst-launch-1.0 -q v4l2src device=/dev/video0 ! video/x-raw,format=NV12,width=640,height=480 ! videoconvert ! videoflip method=counterclockwise ! video/x-raw,format=NV12,width={d},height={d} ! kmssink render-rectangle='<{s}>' > /tmp/camera_preview.log 2>&1",
        .{ dims[1], dims[0], rect },
    ) catch return error.OutOfMemory;
    const argv = state.allocator.alloc([]const u8, 3) catch {
        state.allocator.free(cmd);
        return error.OutOfMemory;
    };
    argv[0] = "/bin/sh";
    argv[1] = "-c";
    argv[2] = cmd;
    state.video_cmd = cmd;
    state.video_argv = argv;
    var child = std.process.Child.init(argv, state.allocator);
    child.stdin_behavior = .Ignore;
    child.stdout_behavior = .Ignore;
    child.stderr_behavior = .Ignore;
    child.spawn() catch |err| {
        std.debug.print("media: camera preview spawn failed {s}\n", .{@errorName(err)});
        stopVideoPipeline(state);
        return err;
    };
    state.video_child = child;
    state.video_paused = false;
    return try simpleOk(arena);
}

fn stopCameraPreview(state: *State, arena: std.mem.Allocator) ![]u8 {
    stopVideoPipeline(state);
    return try simpleOk(arena);
}

fn handleCameraCapture(state: *State, arena: std.mem.Allocator) ![]u8 {
    stopVideoPipeline(state);
    std.fs.cwd().makePath(SCAN_CACHE_DIR) catch {};
    const path = try std.fmt.allocPrint(arena, "{s}/scan_{d}.jpg", .{ SCAN_CACHE_DIR, std.time.milliTimestamp() });
    const cmd = try std.fmt.allocPrint(
        arena,
        "rm -f '{s}'; timeout 12 gst-launch-1.0 -q v4l2src device=/dev/video0 num-buffers=25 ! video/x-raw,format=NV12,width=640,height=480 ! videoconvert ! jpegenc quality=88 ! filesink location='{s}' >/tmp/scan_capture.log 2>&1",
        .{ path, path },
    );
    const ok = runCommand(arena, &.{ "/bin/sh", "-c", cmd });
    const data = std.fs.cwd().readFileAlloc(arena, path, 4 * 1024 * 1024) catch {
        std.debug.print("media: camera capture failed ok={}\n", .{ok});
        return try errBody(arena, "拍照失败，请检查摄像头");
    };
    if (data.len < 2048)
        return try errBody(arena, "拍照失败：画面为空，请对准题目再试");
    const b64_len = std.base64.standard.Encoder.calcSize(data.len);
    const b64 = try arena.alloc(u8, b64_len);
    _ = std.base64.standard.Encoder.encode(b64, data);

    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"path\":");
    try writeJsonStr(out.writer(), path);
    try out.appendSlice(",\"image\":");
    try writeJsonStr(out.writer(), b64);
    try out.append('}');
    return try out.toOwnedSlice();
}

fn parseJson(comptime T: type, allocator: std.mem.Allocator, body: []const u8) !std.json.Parsed(T) {
    return std.json.parseFromSlice(T, allocator, body, .{ .ignore_unknown_fields = true });
}

// ---------- shared network helpers ----------

fn ensureBiliBuvid(state: *State, arena: std.mem.Allocator) !void {
    if (state.bili.get("buvid3") != null and state.bili.get("buvid4") != null)
        return;
    const res = httpRequest(arena, .GET, "https://api.bilibili.com/x/frontend/finger/spi", null, BILI_REFERER, null, null) catch |err| {
        std.debug.print("media: finger failed {s}\n", .{@errorName(err)});
        return err;
    };
    if (res.status != 200) return error.BiliFingerStatus;
    state.bili.mergeSetCookie(res.headers);
    var parsed = parseJson(BiliFingerResp, arena, res.body) catch return error.BiliFingerParse;
    defer parsed.deinit();
    const data = parsed.value.data orelse return error.BiliFingerEmpty;
    if (data.b_3) |b3| {
        if (b3.len > 0) try state.bili.set("buvid3", b3);
    }
    if (data.b_4) |b4| {
        if (b4.len > 0) try state.bili.set("buvid4", b4);
    }
    state.bili.save(BILI_COOKIE_FILE);
}

fn refreshNeteaseLogin(state: *State, arena: std.mem.Allocator) !void {
    const candidates = [_][]const u8{
        "https://music.163.com/api/w/nuser/account/get",
        "https://music.163.com/api/nuser/account/get",
    };
    for (candidates) |url| {
        const cookie = try state.ne.cookieHeader(arena);
        const res = httpRequest(arena, .GET, url, cookie, NET_REFERER, null, null) catch |err| {
            std.debug.print("media: netease me failed {s} {s}\n", .{ @errorName(err), url });
            continue;
        };
        if (res.status != 200) continue;
        state.ne.mergeSetCookie(res.headers);
        var parsed = parseJson(NeAccountResp, arena, res.body) catch continue;
        defer parsed.deinit();
        if (parsed.value.profile) |p| {
            state.ne_logged_in = true;
            try replaceOwned(state.allocator, &state.ne_nickname, p.nickname);
            return;
        }
    }
    state.ne_logged_in = false;
    try replaceOwned(state.allocator, &state.ne_nickname, null);
}

fn refreshBiliNav(state: *State, arena: std.mem.Allocator) !void {
    const cookie = try state.bili.cookieHeader(arena);
    const res = httpRequest(arena, .GET, "https://api.bilibili.com/x/web-interface/nav", cookie, BILI_REFERER, null, null) catch |err| {
        std.debug.print("media: bili nav failed {s}\n", .{@errorName(err)});
        return err;
    };
    if (res.status != 200) return error.BiliNavStatus;
    state.bili.mergeSetCookie(res.headers);
    var parsed = parseJson(BiliNavResp, arena, res.body) catch return error.BiliNavParse;
    defer parsed.deinit();
    if (parsed.value.data) |d| {
        state.bili_logged_in = d.isLogin orelse false;
        if (state.bili_logged_in) {
            try replaceOwned(state.allocator, &state.bili_uname, d.uname);
            if (d.mid) |mid| {
                var buf: [32]u8 = undefined;
                const s = try std.fmt.bufPrint(&buf, "{d}", .{mid});
                try replaceOwned(state.allocator, &state.bili_mid, s);
            } else {
                try replaceOwned(state.allocator, &state.bili_mid, null);
            }
        } else {
            try replaceOwned(state.allocator, &state.bili_uname, null);
            try replaceOwned(state.allocator, &state.bili_mid, null);
        }
        if (d.wbi_img) |w| {
            if (w.img_url) |u| {
                const key = extractWbiKey(u);
                try replaceOwned(state.allocator, &state.bili_wbi_img, key);
            }
            if (w.sub_url) |u| {
                const key = extractWbiKey(u);
                try replaceOwned(state.allocator, &state.bili_wbi_sub, key);
            }
        }
    } else {
        state.bili_logged_in = false;
    }
}

fn extractWbiKey(url: []const u8) []const u8 {
    const slash = std.mem.lastIndexOfScalar(u8, url, '/') orelse return url;
    const fname = url[slash + 1 ..];
    const dot = std.mem.lastIndexOfScalar(u8, fname, '.') orelse return fname;
    return fname[0..dot];
}

const WBI_MIXIN = [_]usize{
    46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
    27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13,
    37, 48, 7, 16, 24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4,
    22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36, 20, 34, 44, 52,
};

const BiliParam = struct { key: []const u8, value: []const u8 };

fn buildWbiQuery(state: *State, arena: std.mem.Allocator, params: []const BiliParam) ![]u8 {
    const img = state.bili_wbi_img orelse return error.BiliWbiMissing;
    const sub = state.bili_wbi_sub orelse return error.BiliWbiMissing;
    const raw = try std.mem.concat(arena, u8, &.{ img, sub });
    var mixin: [32]u8 = undefined;
    for (0..32) |i| mixin[i] = raw[WBI_MIXIN[i]];

    var list = std.ArrayList(BiliParam).init(arena);
    defer list.deinit();
    try list.appendSlice(params);
    var tsbuf: [24]u8 = undefined;
    const wts = try std.fmt.bufPrint(&tsbuf, "{d}", .{std.time.timestamp()});
    try list.append(.{ .key = "wts", .value = wts });

    var i: usize = 1;
    while (i < list.items.len) : (i += 1) {
        var j = i;
        while (j > 0 and std.mem.order(u8, list.items[j - 1].key, list.items[j].key) == .gt) : (j -= 1) {
            const tmp = list.items[j - 1];
            list.items[j - 1] = list.items[j];
            list.items[j] = tmp;
        }
    }

    var query = std.ArrayList(u8).init(arena);
    errdefer query.deinit();
    for (list.items) |p| try appendWbiParam(&query, p.key, p.value);

    var md5 = std.crypto.hash.Md5.init(.{});
    md5.update(query.items);
    md5.update(&mixin);
    var digest: [16]u8 = undefined;
    md5.final(&digest);
    const hex = "0123456789abcdef";
    var hexbuf: [32]u8 = undefined;
    for (digest, 0..) |b, k| {
        hexbuf[2 * k] = hex[b >> 4];
        hexbuf[2 * k + 1] = hex[b & 0xf];
    }

    try query.appendSlice("&w_rid=");
    try query.appendSlice(&hexbuf);
    return try query.toOwnedSlice();
}

fn appendWbiParam(list: *std.ArrayList(u8), key: []const u8, value: []const u8) !void {
    if (list.items.len > 0) try list.append('&');
    try list.appendSlice(key);
    try list.append('=');
    const encoded = try percentEncode(list.allocator, value, true);
    defer list.allocator.free(encoded);
    try list.appendSlice(encoded);
}

// forward declare for stateWbiImg? no.

// ---------- response helpers ----------

fn sendBody(conn: std.net.Server.Connection, body: []const u8) void {
    var header_buf: [256]u8 = undefined;
    const header = std.fmt.bufPrint(
        &header_buf,
        "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {d}\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n",
        .{body.len},
    ) catch return;
    conn.stream.writeAll(header) catch return;
    conn.stream.writeAll(body) catch return;
}

fn simpleOk(allocator: std.mem.Allocator) ![]u8 {
    return try allocator.dupe(u8, "{\"ok\":true}");
}

// ---------- NetEase handlers ----------

fn handleNeteaseQrStart(state: *State, arena: std.mem.Allocator) ![]u8 {
    const cookie = try state.ne.cookieHeader(arena);
    const start_body = "type=1&noCheckToken=true";
    const extra = [_]std.http.Header{
        .{ .name = "Origin", .value = "https://music.163.com" },
    };
    const res = httpRequestEx(arena, .POST, "https://music.163.com/api/login/qrcode/unikey", cookie, NET_REFERER, start_body, "application/x-www-form-urlencoded", &extra) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (res.status != 200) return try errBody(arena, "网易云二维码请求失败");
    state.ne.mergeSetCookie(res.headers);
    state.ne.save(NE_COOKIE_FILE);
    var parsed = parseJson(NeQrStart, arena, res.body) catch return try errBody(arena, "网易云二维码响应异常");
    defer parsed.deinit();
    if ((parsed.value.code orelse 0) != 200 or parsed.value.unikey == null)
        return try errBody(arena, "网易云二维码获取失败");
    const key = parsed.value.unikey.?;
    // Official web QR flow (ctWebLogin.main.js): the QR URL and poll are bound by a
    // chainId of the form v1_<sDeviceId>_web_login_<ms>.
    const rand = std.crypto.random.intRangeLessThan(u32, 0, 1000000);
    const chain_id = std.fmt.allocPrint(arena, "v1_unknown-{d}_web_login_{d}", .{ rand, std.time.milliTimestamp() }) catch
        return try errBody(arena, "内存不足");
    try replaceOwned(state.allocator, &state.ne_chain_id, chain_id);
    const qr_url = std.fmt.allocPrint(
        arena,
        "https://music.163.com/st/platform/scanlogin?codekey={s}&chainId={s}&hdw_device=web&hdw_appid=web&hitExp=1",
        .{ key, chain_id },
    ) catch return try errBody(arena, "内存不足");
    std.debug.print("media: ne qr start key_len={d} chain={s}\n", .{ key.len, chain_id });
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"key\":");
    try writeJsonStr(out.writer(), key);
    try out.appendSlice(",\"url\":");
    try writeJsonStr(out.writer(), qr_url);
    try out.appendSlice(",\"chain_id\":");
    try writeJsonStr(out.writer(), chain_id);
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleNeteaseQrPoll(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const key = query.get("key") orelse return try errBody(arena, "缺少二维码 key");
    const chain = state.ne_chain_id orelse "";
    if (chain.len == 0)
        return try errBody(arena, "登录会话已失效，请刷新二维码");
    const cookie = try state.ne.cookieHeader(arena);
    var form = std.ArrayList(u8).init(arena);
    defer form.deinit();
    try form.appendSlice("key=");
    try form.appendSlice(try percentEncode(arena, key, false));
    try form.appendSlice("&type=1&noCheckToken=true&ydDeviceToken=&secureCaptcha=");
    const extra = [_]std.http.Header{
        .{ .name = "Origin", .value = "https://music.163.com" },
        .{ .name = "X-loginMethod", .value = "QrCode" },
        .{ .name = "x-login-chain-id", .value = chain },
    };
    var res: HttpResult = undefined;
    var attempt: usize = 0;
    while (attempt < 2) : (attempt += 1) {
        res = httpRequestEx(arena, .POST, "https://music.163.com/api/login/qrcode/client/login", cookie, NET_REFERER, form.items, "application/x-www-form-urlencoded", &extra) catch {
            if (attempt == 0) {
                std.time.sleep(750 * std.time.ns_per_ms);
                continue;
            }
            return try errBody(arena, "网络错误，请检查 WiFi");
        };
        if (res.status >= 500 and attempt == 0) {
            std.time.sleep(750 * std.time.ns_per_ms);
            continue;
        }
        break;
    }
    if (res.status != 200) {
        std.debug.print("media: ne poll http status={d} headers={d}\n", .{ res.status, res.headers.len });
        return try errBody(arena, "网易云登录状态查询失败");
    }
    var parsed = parseJson(NeQrCheck, arena, res.body) catch return try errBody(arena, "网易云登录状态响应异常");
    defer parsed.deinit();
    const code = parsed.value.code orelse 0;
    if (code != 801)
        std.debug.print("media: ne poll code={d} headers={d} cookie_field={}\n", .{ code, res.headers.len, parsed.value.cookie != null });
    var logged_in = false;
    if (code == 803) {
        state.ne.mergeSetCookie(res.headers);
        if (parsed.value.cookie) |ck|
            state.ne.mergeCookieString(ck);
        state.ne.save(NE_COOKIE_FILE);
        refreshNeteaseLogin(state, arena) catch {};
        if (state.ne_logged_in and state.ne.get("MUSIC_U") != null) {
            logged_in = true;
            std.debug.print("media: netease qr login ok music_u=yes nickname_set={}\n", .{state.ne_nickname != null});
        } else if (state.ne.get("MUSIC_U") != null) {
            // 803 issued MUSIC_U even if the account endpoint was momentarily unavailable.
            state.ne_logged_in = true;
            logged_in = true;
            std.debug.print("media: netease qr 803 with MUSIC_U but account refresh failed\n", .{});
        } else {
            std.debug.print("media: netease qr 803 but no MUSIC_U/cookie\n", .{});
        }
    }
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"code\":");
    try out.writer().print("{d}", .{code});
    try out.appendSlice(",\"logged_in\":");
    try out.writer().print("{s}", .{if (logged_in) "true" else "false"});
    try out.appendSlice(",\"nickname\":");
    try writeJsonStr(out.writer(), state.ne_nickname orelse "");
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleNeteaseImportCookie(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const raw = query.get("cookie") orelse "";
    if (raw.len == 0) return try errBody(arena, "缺少 Cookie");
    if (raw.len > 16384) return try errBody(arena, "Cookie 过长");
    if (std.mem.indexOfScalar(u8, raw, '=') != null) {
        state.ne.mergeCookieString(raw);
    } else {
        state.ne.set("MUSIC_U", raw) catch return try errBody(arena, "内存不足");
    }
    if (state.ne.get("MUSIC_U") == null)
        return try errBody(arena, "Cookie 中没有 MUSIC_U");
    state.ne.save(NE_COOKIE_FILE);
    refreshNeteaseLogin(state, arena) catch {};
    if (!state.ne_logged_in)
        state.ne_logged_in = true;
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"logged_in\":true,\"nickname\":");
    try writeJsonStr(out.writer(), state.ne_nickname orelse "");
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleNeteaseMe(state: *State, arena: std.mem.Allocator) ![]u8 {
    refreshNeteaseLogin(state, arena) catch {
        return try errBody(arena, "网络错误，无法查询网易云登录状态");
    };
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"logged_in\":");
    try out.writer().print("{s}", .{if (state.ne_logged_in) "true" else "false"});
    try out.appendSlice(",\"nickname\":");
    try writeJsonStr(out.writer(), state.ne_nickname orelse "");
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleNeteaseLogout(state: *State, arena: std.mem.Allocator) ![]u8 {
    state.ne.clear();
    state.ne.deleteFile(NE_COOKIE_FILE);
    state.ne_logged_in = false;
    try replaceOwned(state.allocator, &state.ne_nickname, null);
    return try simpleOk(arena);
}

fn handleNeteaseSearch(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const keyword = query.get("keyword") orelse "";
    if (keyword.len == 0) return try errBody(arena, "请输入搜索内容");
    const limit = query.get("limit") orelse "20";
    const enc = try percentEncode(arena, keyword, false);
    const url = try std.fmt.allocPrint(arena, "https://music.163.com/api/search/get/web?s={s}&type=1&offset=0&limit={s}&total=true", .{ enc, limit });
    const cookie = try state.ne.cookieHeader(arena);
    const res = httpRequest(arena, .GET, url, cookie, NET_REFERER, null, null) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (res.status != 200) return try errBody(arena, "网易云搜索请求失败");
    var parsed = parseJson(NeSearchResp, arena, res.body) catch return try errBody(arena, "网易云搜索响应异常");
    defer parsed.deinit();
    if ((parsed.value.code orelse 0) != 200 or parsed.value.result == null)
        return try errBody(arena, "网易云搜索失败");
    const songs = parsed.value.result.?.songs orelse &[_]NeSong{};

    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"songs\":[");
    var first = true;
    for (songs) |song| {
        if (!first) try out.append(',');
        first = false;
        var artist: []const u8 = "未知艺人";
        if (song.artists) |arr| {
            if (arr.len > 0) {
                if (arr[0].name) |n| artist = n;
            }
        } else if (song.ar) |arr| {
            if (arr.len > 0) {
                if (arr[0].name) |n| artist = n;
            }
        }
        var album: []const u8 = "";
        var pic: []const u8 = "";
        if (song.album) |a| {
            if (a.name) |n| album = n;
            if (a.picUrl) |p| pic = p;
        } else if (song.al) |a| {
            if (a.name) |n| album = n;
            if (a.picUrl) |p| pic = p;
        }
        const name_clean = sanitizeLabel(arena, song.name orelse "") catch (song.name orelse "");
        const artist_clean = sanitizeLabel(arena, artist) catch artist;
        try out.appendSlice("{\"id\":");
        try out.writer().print("{d}", .{song.id});
        try out.appendSlice(",\"name\":");
        try writeJsonStr(out.writer(), name_clean);
        try out.appendSlice(",\"artist\":");
        try writeJsonStr(out.writer(), artist_clean);
        try out.appendSlice(",\"album\":");
        try writeJsonStr(out.writer(), album);
        try out.appendSlice(",\"duration\":");
        try out.writer().print("{d}", .{song.duration orelse 0});
        try out.appendSlice(",\"pic\":");
        try writeJsonStr(out.writer(), pic);
        try out.append('}');
    }
    try out.appendSlice("]}");
    return try out.toOwnedSlice();
}

fn handleNeteaseSongUrl(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const id = query.get("id") orelse return try errBody(arena, "缺少歌曲 id");
    const url = try std.fmt.allocPrint(arena, "https://music.163.com/api/song/enhance/player/url?ids=[{s}]&br=320000", .{id});
    const cookie = try state.ne.cookieHeader(arena);
    const res = httpRequest(arena, .GET, url, cookie, NET_REFERER, null, null) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (res.status != 200) return try errBody(arena, "网易云播放地址请求失败");
    var parsed = parseJson(NeUrlResp, arena, res.body) catch return try errBody(arena, "网易云播放地址响应异常");
    defer parsed.deinit();
    const items = parsed.value.data orelse return try errBody(arena, "没有可播放的音频");
    if (items.len == 0 or items[0].url == null)
        return try errBody(arena, "该歌曲暂时无法播放（可能需要 VIP 或版权受限）");
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"url\":");
    try writeJsonStr(out.writer(), items[0].url.?);
    try out.appendSlice(",\"br\":");
    try out.writer().print("{d}", .{items[0].br orelse 0});
    try out.appendSlice(",\"size\":");
    try out.writer().print("{d}", .{items[0].size orelse 0});
    try out.append('}');
    return try out.toOwnedSlice();
}

// ---------- Bilibili handlers ----------

fn handleBiliMe(state: *State, arena: std.mem.Allocator) ![]u8 {
    refreshBiliNav(state, arena) catch {
        return try errBody(arena, "网络错误，无法查询 B 站登录状态");
    };
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"logged_in\":");
    try out.writer().print("{s}", .{if (state.bili_logged_in) "true" else "false"});
    try out.appendSlice(",\"nickname\":");
    try writeJsonStr(out.writer(), state.bili_uname orelse "");
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleBiliQrStart(state: *State, arena: std.mem.Allocator) ![]u8 {
    ensureBiliBuvid(state, arena) catch {};
    const cookie = try state.bili.cookieHeader(arena);
    const res = httpRequest(arena, .GET, "https://passport.bilibili.com/x/passport-login/web/qrcode/generate?source=main-fe-header", cookie, BILI_REFERER, null, null) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (res.status != 200) return try errBody(arena, "B 站二维码请求失败");
    state.bili.mergeSetCookie(res.headers);
    state.bili.save(BILI_COOKIE_FILE);
    var parsed = parseJson(BiliQrResp, arena, res.body) catch return try errBody(arena, "B 站二维码响应异常");
    defer parsed.deinit();
    const data = parsed.value.data orelse return try errBody(arena, "B 站二维码获取失败");
    if (data.url == null or data.qrcode_key == null) return try errBody(arena, "B 站二维码获取失败");
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"key\":");
    try writeJsonStr(out.writer(), data.qrcode_key.?);
    try out.appendSlice(",\"url\":");
    try writeJsonStr(out.writer(), data.url.?);
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleBiliQrPoll(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const key = query.get("key") orelse return try errBody(arena, "缺少二维码 key");
    const enc = try percentEncode(arena, key, false);
    const url = try std.fmt.allocPrint(arena, "https://passport.bilibili.com/x/passport-login/web/qrcode/poll?qrcode_key={s}&source=main-fe-header", .{enc});
    const cookie = try state.bili.cookieHeader(arena);
    const res = httpRequest(arena, .GET, url, cookie, BILI_REFERER, null, null) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (res.status != 200) return try errBody(arena, "B 站登录状态查询失败");
    var parsed = parseJson(BiliQrPollResp, arena, res.body) catch return try errBody(arena, "B 站登录状态响应异常");
    defer parsed.deinit();
    const data = parsed.value.data;
    const code: i64 = if (data) |d| (d.code orelse -1) else -1;
    var logged_in = false;
    if (code == 0) {
        state.bili.mergeSetCookie(res.headers);
        if (data) |d| {
            if (d.url) |u| state.bili.mergeUrlCookies(arena, u);
        }
        state.bili.save(BILI_COOKIE_FILE);
        refreshBiliNav(state, arena) catch {};
        logged_in = state.bili_logged_in and state.bili.get("SESSDATA") != null;
        if (!logged_in) {
            std.debug.print("media: bili qr success but no SESSDATA/login\n", .{});
        }
    }
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"code\":");
    try out.writer().print("{d}", .{code});
    try out.appendSlice(",\"logged_in\":");
    try out.writer().print("{s}", .{if (logged_in) "true" else "false"});
    try out.appendSlice(",\"nickname\":");
    try writeJsonStr(out.writer(), state.bili_uname orelse "");
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleBiliLogout(state: *State, arena: std.mem.Allocator) ![]u8 {
    state.bili.clear();
    state.bili.deleteFile(BILI_COOKIE_FILE);
    state.bili_logged_in = false;
    try replaceOwned(state.allocator, &state.bili_uname, null);
    try replaceOwned(state.allocator, &state.bili_mid, null);
    return try simpleOk(arena);
}

fn handleBiliSearch(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const keyword = query.get("keyword") orelse "";
    if (keyword.len == 0) return try errBody(arena, "请输入搜索内容");
    const page_raw = query.get("page") orelse "1";
    const page_i = std.fmt.parseInt(i64, page_raw, 10) catch 1;
    const page = if (page_i < 1) 1 else page_i;
    ensureBiliBuvid(state, arena) catch {};

    var parsed_opt: ?std.json.Parsed(BiliSearchResp) = null;
    var attempts: usize = 0;
    while (attempts < 3) : (attempts += 1) {
        if (state.bili_wbi_img == null or state.bili_wbi_sub == null)
            refreshBiliNav(state, arena) catch {};
        if (state.bili_wbi_img == null or state.bili_wbi_sub == null) {
            std.time.sleep(600 * std.time.ns_per_ms);
            continue;
        }
        var page_buf: [24]u8 = undefined;
        const page_s = std.fmt.bufPrint(&page_buf, "{d}", .{page}) catch "1";
        const params = [_]BiliParam{
            .{ .key = "keyword", .value = keyword },
            .{ .key = "page", .value = page_s },
            .{ .key = "page_size", .value = "50" },
            .{ .key = "search_type", .value = "video" },
            .{ .key = "web_location", .value = "1430654" },
        };
        const wbi_query = buildWbiQuery(state, arena, &params) catch {
            refreshBiliNav(state, arena) catch {};
            std.time.sleep(600 * std.time.ns_per_ms);
            continue;
        };
        const url = std.fmt.allocPrint(arena, "https://api.bilibili.com/x/web-interface/wbi/search/type?{s}", .{wbi_query}) catch return try errBody(arena, "内存不足");
        const cookie = state.bili.cookieHeader(arena) catch null;
        const res = httpRequest(arena, .GET, url, cookie, BILI_REFERER, null, null) catch {
            std.time.sleep(600 * std.time.ns_per_ms);
            continue;
        };
        if (res.status == 200) {
            if (parseJson(BiliSearchResp, arena, res.body)) |p| {
                if ((p.value.code orelse -1) == 0 and p.value.data != null) {
                    parsed_opt = p;
                    break;
                }
                p.deinit();
            } else |_| {}
        }
        refreshBiliNav(state, arena) catch {};
        std.time.sleep(700 * std.time.ns_per_ms);
    }
    if (parsed_opt == null)
        return try errBody(arena, "B 站搜索失败，请稍后重试");
    var parsed = parsed_opt.?;
    defer parsed.deinit();
    const data = parsed.value.data.?;
    const videos = data.result orelse &[_]BiliSearchVideo{};
    const total = data.numResults orelse 0;
    const num_pages = data.numPages orelse 0;
    const has_more = if (num_pages > 0) page < num_pages else videos.len >= 50;

    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"videos\":[");
    var first = true;
    for (videos) |v| {
        const bvid = v.bvid orelse continue;
        if (bvid.len == 0) continue;
        const clean_title = stripTags(arena, v.title orelse "") catch (v.title orelse "");
        const clean_author = stripTags(arena, v.author orelse "") catch (v.author orelse "");
        if (!first) try out.append(',');
        first = false;
        try out.appendSlice("{\"bvid\":");
        try writeJsonStr(out.writer(), bvid);
        try out.appendSlice(",\"title\":");
        try writeJsonStr(out.writer(), clean_title);
        try out.appendSlice(",\"author\":");
        try writeJsonStr(out.writer(), clean_author);
        try out.appendSlice(",\"duration\":");
        try writeJsonStr(out.writer(), std.mem.trim(u8, v.duration orelse "", " \t"));
        try out.appendSlice(",\"pic\":");
        try writeJsonStr(out.writer(), v.pic orelse "");
        try out.append('}');
    }
    try out.appendSlice("],\"total\":");
    try out.writer().print("{d}", .{total});
    try out.appendSlice(",\"page\":");
    try out.writer().print("{d}", .{page});
    try out.appendSlice(",\"has_more\":");
    try out.writer().print("{s}", .{if (has_more) "true" else "false"});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleBiliSearchUsers(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const keyword = query.get("keyword") orelse "";
    if (keyword.len == 0) return try errBody(arena, "请输入 UP 主名称");
    const page_raw = query.get("page") orelse "1";
    const page_i = std.fmt.parseInt(i64, page_raw, 10) catch 1;
    const page = if (page_i < 1) 1 else page_i;
    ensureBiliBuvid(state, arena) catch {};

    var parsed_opt: ?std.json.Parsed(BiliUserSearchResp) = null;
    var attempts: usize = 0;
    while (attempts < 3) : (attempts += 1) {
        if (state.bili_wbi_img == null or state.bili_wbi_sub == null)
            refreshBiliNav(state, arena) catch {};
        if (state.bili_wbi_img == null or state.bili_wbi_sub == null) {
            std.time.sleep(600 * std.time.ns_per_ms);
            continue;
        }
        var page_buf: [24]u8 = undefined;
        const page_s = std.fmt.bufPrint(&page_buf, "{d}", .{page}) catch "1";
        const params = [_]BiliParam{
            .{ .key = "keyword", .value = keyword },
            .{ .key = "page", .value = page_s },
            .{ .key = "page_size", .value = "50" },
            .{ .key = "search_type", .value = "bili_user" },
            .{ .key = "web_location", .value = "1430654" },
        };
        const wbi_query = buildWbiQuery(state, arena, &params) catch {
            refreshBiliNav(state, arena) catch {};
            std.time.sleep(600 * std.time.ns_per_ms);
            continue;
        };
        const url = std.fmt.allocPrint(arena, "https://api.bilibili.com/x/web-interface/wbi/search/type?{s}", .{wbi_query}) catch return try errBody(arena, "内存不足");
        const cookie = state.bili.cookieHeader(arena) catch null;
        const res = httpRequest(arena, .GET, url, cookie, BILI_REFERER, null, null) catch {
            std.time.sleep(600 * std.time.ns_per_ms);
            continue;
        };
        if (res.status == 200) {
            if (parseJson(BiliUserSearchResp, arena, res.body)) |p| {
                if ((p.value.code orelse -1) == 0 and p.value.data != null) {
                    parsed_opt = p;
                    break;
                }
                p.deinit();
            } else |_| {}
        }
        refreshBiliNav(state, arena) catch {};
        std.time.sleep(700 * std.time.ns_per_ms);
    }
    if (parsed_opt == null)
        return try errBody(arena, "UP 主搜索失败，请稍后重试");
    var parsed = parsed_opt.?;
    defer parsed.deinit();
    const data = parsed.value.data.?;
    const users = data.result orelse &[_]BiliUser{};
    const total = data.numResults orelse 0;
    const num_pages = data.numPages orelse 0;
    const has_more = if (num_pages > 0) page < num_pages else users.len >= 50;

    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"users\":[");
    var first = true;
    for (users) |u| {
        const mid = u.mid orelse continue;
        if (mid <= 0) continue;
        const clean_name = stripTags(arena, u.uname orelse "") catch (u.uname orelse "");
        const clean_sign = stripTags(arena, u.usign orelse "") catch (u.usign orelse "");
        if (!first) try out.append(',');
        first = false;
        try out.appendSlice("{\"mid\":");
        try out.writer().print("{d}", .{mid});
        try out.appendSlice(",\"name\":");
        try writeJsonStr(out.writer(), clean_name);
        try out.appendSlice(",\"sign\":");
        try writeJsonStr(out.writer(), clean_sign);
        try out.appendSlice(",\"fans\":");
        try out.writer().print("{d}", .{u.fans orelse 0});
        try out.appendSlice(",\"videos\":");
        try out.writer().print("{d}", .{u.videos orelse 0});
        try out.appendSlice(",\"pic\":");
        try writeJsonStr(out.writer(), u.upic orelse "");
        try out.append('}');
    }
    try out.appendSlice("],\"total\":");
    try out.writer().print("{d}", .{total});
    try out.appendSlice(",\"page\":");
    try out.writer().print("{d}", .{page});
    try out.appendSlice(",\"has_more\":");
    try out.writer().print("{s}", .{if (has_more) "true" else "false"});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleBiliUserVideos(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const mid = query.get("mid") orelse "";
    if (mid.len == 0) return try errBody(arena, "缺少 UP 主 id");
    const page_raw = query.get("page") orelse "1";
    const page_i = std.fmt.parseInt(i64, page_raw, 10) catch 1;
    const page = if (page_i < 1) 1 else page_i;
    ensureBiliBuvid(state, arena) catch {};

    var parsed_opt: ?std.json.Parsed(BiliSpaceResp) = null;
    var attempts: usize = 0;
    while (attempts < 4) : (attempts += 1) {
        if (state.bili_wbi_img == null or state.bili_wbi_sub == null)
            refreshBiliNav(state, arena) catch {};
        if (state.bili_wbi_img == null or state.bili_wbi_sub == null) {
            std.time.sleep(800 * std.time.ns_per_ms);
            continue;
        }
        const pause_ms: u64 = if (attempts > 0) 1500 else 400;
        std.time.sleep(pause_ms * std.time.ns_per_ms);
        var page_buf: [24]u8 = undefined;
        const page_s = std.fmt.bufPrint(&page_buf, "{d}", .{page}) catch "1";
        const params = [_]BiliParam{
            .{ .key = "mid", .value = mid },
            .{ .key = "ps", .value = "30" },
            .{ .key = "pn", .value = page_s },
            .{ .key = "order", .value = "pubdate" },
            .{ .key = "tid", .value = "0" },
            .{ .key = "platform", .value = "web" },
            .{ .key = "web_location", .value = "1550101" },
            .{ .key = "dm_img_list", .value = "[]" },
            .{ .key = "dm_img_str", .value = DM_IMG_STR },
            .{ .key = "dm_cover_img_str", .value = DM_COVER_IMG_STR },
            .{ .key = "dm_img_inter", .value = DM_IMG_INTER },
        };
        const wbi_query = buildWbiQuery(state, arena, &params) catch {
            refreshBiliNav(state, arena) catch {};
            std.time.sleep(800 * std.time.ns_per_ms);
            continue;
        };
        const url = std.fmt.allocPrint(arena, "https://api.bilibili.com/x/space/wbi/arc/search?{s}", .{wbi_query}) catch return try errBody(arena, "内存不足");
        const cookie = state.bili.cookieHeader(arena) catch null;
        const res = httpRequest(arena, .GET, url, cookie, BILI_REFERER, null, null) catch {
            std.time.sleep(1000 * std.time.ns_per_ms);
            continue;
        };
        if (res.status == 200) {
            if (parseJson(BiliSpaceResp, arena, res.body)) |p| {
                if ((p.value.code orelse -1) == 0 and p.value.data != null) {
                    parsed_opt = p;
                    break;
                }
                std.debug.print("media: space code={d} attempt={d}\n", .{ p.value.code orelse -1, attempts + 1 });
                p.deinit();
            } else |_| {}
        } else {
            std.debug.print("media: space status={d} attempt={d}\n", .{ res.status, attempts + 1 });
        }
        refreshBiliNav(state, arena) catch {};
    }
    if (parsed_opt == null)
        return try errBody(arena, "UP 主视频加载失败，请稍后重试");
    var parsed = parsed_opt.?;
    defer parsed.deinit();
    const data = parsed.value.data.?;
    const pd = data.page;
    const total = if (pd) |p| (p.count orelse 0) else 0;
    const ps = if (pd) |p| (p.ps orelse 30) else 30;
    const videos = if (data.list) |l| (l.vlist orelse &[_]BiliSearchVideo{}) else &[_]BiliSearchVideo{};
    const has_more = page * ps < total;

    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"videos\":[");
    var first = true;
    for (videos) |v| {
        const bvid = v.bvid orelse continue;
        if (bvid.len == 0) continue;
        const clean_title = stripTags(arena, v.title orelse "") catch (v.title orelse "");
        const clean_author = stripTags(arena, v.author orelse "") catch (v.author orelse "");
        if (!first) try out.append(',');
        first = false;
        try out.appendSlice("{\"bvid\":");
        try writeJsonStr(out.writer(), bvid);
        try out.appendSlice(",\"title\":");
        try writeJsonStr(out.writer(), clean_title);
        try out.appendSlice(",\"author\":");
        try writeJsonStr(out.writer(), clean_author);
        try out.appendSlice(",\"duration\":");
        try writeJsonStr(out.writer(), std.mem.trim(u8, v.length orelse v.duration orelse "", " \t"));
        try out.appendSlice(",\"pic\":");
        try writeJsonStr(out.writer(), v.pic orelse "");
        try out.append('}');
    }
    try out.appendSlice("],\"total\":");
    try out.writer().print("{d}", .{total});
    try out.appendSlice(",\"page\":");
    try out.writer().print("{d}", .{page});
    try out.appendSlice(",\"has_more\":");
    try out.writer().print("{s}", .{if (has_more) "true" else "false"});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn httpifyBiliVideo(arena: std.mem.Allocator, url: []const u8) ![]const u8 {
    if (std.mem.startsWith(u8, url, "https://") and std.mem.indexOf(u8, url, "bilivideo.com") != null) {
        return try std.fmt.allocPrint(arena, "http://{s}", .{url[8..]});
    }
    return url;
}

fn downloadFile(allocator: std.mem.Allocator, url: []const u8, path: []const u8, cookie: ?[]const u8) !u64 {
    var hdrs: [2]std.http.Header = undefined;
    var hcount: usize = 0;
    hdrs[hcount] = .{ .name = "Referer", .value = BILI_REFERER };
    hcount += 1;
    if (cookie) |c| {
        if (c.len > 0) {
            hdrs[hcount] = .{ .name = "Cookie", .value = c };
            hcount += 1;
        }
    }
    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();
    var buf = std.ArrayList(u8).init(allocator);
    defer buf.deinit();
    const res = client.fetch(.{
        .location = .{ .url = url },
        .method = .GET,
        .headers = .{ .user_agent = .{ .override = UA } },
        .extra_headers = hdrs[0..hcount],
        .response_storage = .{ .dynamic = &buf },
        .max_append_size = MAX_VIDEO_BYTES,
    }) catch |err| {
        std.debug.print("media: video download failed {s}\n", .{@errorName(err)});
        return err;
    };
    const status = @intFromEnum(res.status);
    if (status != 200 and status != 206) {
        std.debug.print("media: video download status {d}\n", .{status});
        return error.VideoDownloadStatus;
    }
    try std.fs.cwd().makePath("/userdata/f6app/cache");
    var file = try std.fs.cwd().createFile(path, .{ .truncate = true });
    defer file.close();
    try file.writeAll(buf.items);
    return buf.items.len;
}

fn stopVideoPipeline(state: *State) void {
    if (state.video_child) |*child| {
        if (state.video_paused) {
            std.posix.kill(child.id, std.posix.SIG.CONT) catch {};
            state.video_paused = false;
        }
        std.posix.kill(child.id, std.posix.SIG.TERM) catch {};
        _ = child.wait() catch {};
        state.video_child = null;
    }
    if (state.video_cmd) |cmd| {
        state.allocator.free(cmd);
        state.video_cmd = null;
    }
    if (state.video_argv) |argv| {
        state.allocator.free(argv);
        state.video_argv = null;
    }
    _ = audioOff(state.allocator);
}

fn startVideoPipeline(state: *State, arena: std.mem.Allocator, url: []const u8, mute: bool, rect: []const u8) !void {
    _ = arena;
    if (std.mem.indexOfScalar(u8, url, '\'') != null)
        return error.BadVideoUrl;
    stopVideoPipeline(state);
    if (!audioOn(state.allocator)) {
        std.debug.print("media: audioOn failed for video\n", .{});
    }
    const gain: []const u8 = if (mute) "0.0" else "1.0";
    const cmd = std.fmt.allocPrint(
        state.allocator,
        "exec /usr/bin/gst-launch-1.0 -q souphttpsrc location='{s}' ! qtdemux name=d d.video_0 ! queue ! h264parse ! mppvideodec ! videoconvert ! videoflip method=counterclockwise ! kmssink render-rectangle='<{s}>' d.audio_0 ! queue ! aacparse ! faad ! audioconvert ! volume volume={s} ! alsasink > /tmp/bili_video.log 2>&1",
        .{ url, rect, gain },
    ) catch return error.OutOfMemory;
    const argv = state.allocator.alloc([]const u8, 3) catch {
        state.allocator.free(cmd);
        return error.OutOfMemory;
    };
    argv[0] = "/bin/sh";
    argv[1] = "-c";
    argv[2] = cmd;
    state.video_cmd = cmd;
    state.video_argv = argv;
    var child = std.process.Child.init(argv, state.allocator);
    child.stdin_behavior = .Ignore;
    child.stdout_behavior = .Ignore;
    child.stderr_behavior = .Ignore;
    child.spawn() catch |err| {
        std.debug.print("media: video spawn failed {s}\n", .{@errorName(err)});
        stopVideoPipeline(state);
        return err;
    };
    state.video_child = child;
    state.video_paused = false;
}

fn handleBiliPlay(state: *State, arena: std.mem.Allocator, query: std.StringHashMap([]const u8)) ![]u8 {
    const bvid = query.get("bvid") orelse return try errBody(arena, "缺少视频 id");
    ensureBiliBuvid(state, arena) catch {};
    const cookie = try state.bili.cookieHeader(arena);

    // view
    const view_url = try std.fmt.allocPrint(arena, "https://api.bilibili.com/x/web-interface/view?bvid={s}", .{bvid});
    const vres = httpRequest(arena, .GET, view_url, cookie, BILI_REFERER, null, null) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (vres.status != 200) return try errBody(arena, "B 站视频信息请求失败");
    var vparsed = parseJson(BiliViewResp, arena, vres.body) catch return try errBody(arena, "B 站视频信息响应异常");
    defer vparsed.deinit();
    if (vparsed.value.code != 0 or vparsed.value.data == null or vparsed.value.data.?.cid == null)
        return try errBody(arena, "该视频暂时无法获取");
    const vdata = vparsed.value.data.?;
    const cid = vdata.cid.?;

    // playurl
    const play_url = try std.fmt.allocPrint(arena, "https://api.bilibili.com/x/player/playurl?bvid={s}&cid={d}&qn=16&fnval=1&platform=html5&high_quality=1&fourk=0", .{ bvid, cid });
    const pres = httpRequest(arena, .GET, play_url, cookie, BILI_REFERER, null, null) catch {
        return try errBody(arena, "网络错误，请检查 WiFi");
    };
    if (pres.status != 200) return try errBody(arena, "B 站播放地址请求失败");
    var pparsed = parseJson(BiliPlayResp, arena, pres.body) catch return try errBody(arena, "B 站播放地址响应异常");
    defer pparsed.deinit();
    if (pparsed.value.code != 0 or pparsed.value.data == null)
        return try errBody(arena, "该视频暂时无法播放（可能需要登录）");
    const pdata = pparsed.value.data.?;
    const durls = pdata.durl orelse return try errBody(arena, "该视频没有可用的 MP4 流");
    if (durls.len == 0 or durls[0].url == null)
        return try errBody(arena, "该视频没有可用的播放地址");
    if (durls.len > 1)
        return try errBody(arena, "该视频分段较多，暂不支持一次播放");
    const stream_size: i64 = durls[0].size orelse 0;
    const mute = if (query.get("mute")) |m| std.mem.eql(u8, m, "1") else false;
    const rect = safeRect(query.get("rect"), "96,448,288,512");
    startVideoPipeline(state, arena, durls[0].url.?, mute, rect) catch {
        return try errBody(arena, "视频播放启动失败");
    };

    const raw_author = if (vdata.owner) |o| (o.name orelse "") else "";
    const title_clean = sanitizeLabel(arena, vdata.title orelse "") catch (vdata.title orelse "");
    const author_clean = sanitizeLabel(arena, raw_author) catch raw_author;
    const desc_clean = sanitizeLabel(arena, vdata.desc orelse "") catch (vdata.desc orelse "");
    var out = std.ArrayList(u8).init(arena);
    errdefer out.deinit();
    try out.appendSlice("{\"ok\":true,\"bvid\":");
    try writeJsonStr(out.writer(), bvid);
    try out.appendSlice(",\"title\":");
    try writeJsonStr(out.writer(), title_clean);
    try out.appendSlice(",\"author\":");
    try writeJsonStr(out.writer(), author_clean);
    try out.appendSlice(",\"desc\":");
    try writeJsonStr(out.writer(), desc_clean);
    try out.appendSlice(",\"duration\":");
    try out.writer().print("{d}", .{vdata.duration orelse 0});
    try out.appendSlice(",\"size\":");
    try out.writer().print("{d}", .{stream_size});
    try out.append('}');
    return try out.toOwnedSlice();
}

fn handleBiliPause(state: *State, arena: std.mem.Allocator) ![]u8 {
    if (state.video_child) |child| {
        if (!state.video_paused) {
            std.posix.kill(child.id, std.posix.SIG.STOP) catch {};
            state.video_paused = true;
        }
        var out = std.ArrayList(u8).init(arena);
        try out.appendSlice("{\"ok\":true,\"paused\":true}");
        return try out.toOwnedSlice();
    }
    return try errBody(arena, "当前没有播放中的视频");
}

fn handleBiliResume(state: *State, arena: std.mem.Allocator) ![]u8 {
    if (state.video_child) |child| {
        if (state.video_paused) {
            std.posix.kill(child.id, std.posix.SIG.CONT) catch {};
            state.video_paused = false;
        }
        var out = std.ArrayList(u8).init(arena);
        try out.appendSlice("{\"ok\":true,\"paused\":false}");
        return try out.toOwnedSlice();
    }
    return try errBody(arena, "当前没有播放中的视频");
}

fn handleBiliStop(state: *State, arena: std.mem.Allocator) ![]u8 {
    stopVideoPipeline(state);
    return try simpleOk(arena);
}

// ---------- request routing ----------

fn route(state: *State, arena: std.mem.Allocator, path: []const u8, query: std.StringHashMap([]const u8)) ![]u8 {
    if (std.mem.eql(u8, path, "/ping")) return try simpleOk(arena);
    if (std.mem.eql(u8, path, "/netease/qr/start")) return try handleNeteaseQrStart(state, arena);
    if (std.mem.eql(u8, path, "/netease/qr/poll")) return try handleNeteaseQrPoll(state, arena, query);
    if (std.mem.eql(u8, path, "/netease/me")) return try handleNeteaseMe(state, arena);
    if (std.mem.eql(u8, path, "/netease/cookie")) return try handleNeteaseImportCookie(state, arena, query);
    if (std.mem.eql(u8, path, "/netease/logout")) return try handleNeteaseLogout(state, arena);
    if (std.mem.eql(u8, path, "/netease/search")) return try handleNeteaseSearch(state, arena, query);
    if (std.mem.eql(u8, path, "/netease/songurl")) return try handleNeteaseSongUrl(state, arena, query);

    if (std.mem.eql(u8, path, "/bili/me")) return try handleBiliMe(state, arena);
    if (std.mem.eql(u8, path, "/bili/qr/start")) return try handleBiliQrStart(state, arena);
    if (std.mem.eql(u8, path, "/bili/qr/poll")) return try handleBiliQrPoll(state, arena, query);
    if (std.mem.eql(u8, path, "/bili/logout")) return try handleBiliLogout(state, arena);
    if (std.mem.eql(u8, path, "/bili/search")) return try handleBiliSearch(state, arena, query);
    if (std.mem.eql(u8, path, "/bili/search/users")) return try handleBiliSearchUsers(state, arena, query);
    if (std.mem.eql(u8, path, "/bili/user/videos")) return try handleBiliUserVideos(state, arena, query);
    if (std.mem.eql(u8, path, "/bili/video/play")) return try handleBiliPlay(state, arena, query);
    if (std.mem.eql(u8, path, "/bili/video/pause")) return try handleBiliPause(state, arena);
    if (std.mem.eql(u8, path, "/bili/video/resume")) return try handleBiliResume(state, arena);
    if (std.mem.eql(u8, path, "/bili/video/stop")) return try handleBiliStop(state, arena);

    if (std.mem.eql(u8, path, "/audio/on")) {
        const ok = audioOn(arena);
        return try if (ok) simpleOk(arena) else errBody(arena, "无法打开扬声器");
    }
    if (std.mem.eql(u8, path, "/audio/off")) {
        _ = audioOff(arena);
        return try simpleOk(arena);
    }
    if (std.mem.eql(u8, path, "/audio/volume")) return try handleVolume(state, arena, query);
    if (std.mem.eql(u8, path, "/camera/capture")) return try handleCameraCapture(state, arena);
    if (std.mem.eql(u8, path, "/camera/preview/start")) return try startCameraPreview(state, arena, query);
    if (std.mem.eql(u8, path, "/camera/preview/stop")) return try stopCameraPreview(state, arena);
    if (std.mem.eql(u8, path, "/camera/light")) return try handleCameraLight(state, arena, query);
    if (std.mem.eql(u8, path, "/launcher/hide_media")) return try handleHideMedia(state, arena, query);
    return try errBody(arena, "not found");
}

fn handleConnection(state: *State, conn: std.net.Server.Connection, arena: std.mem.Allocator) void {
    var buf: [8192]u8 = undefined;
    var total: usize = 0;
    while (total < buf.len) {
        const n = conn.stream.read(buf[total..]) catch return;
        if (n == 0) break;
        total += n;
        if (std.mem.indexOf(u8, buf[0..total], "\r\n\r\n") != null) break;
    }
    if (total == 0) return;
    const line_end = std.mem.indexOf(u8, buf[0..total], "\r\n") orelse total;
    const line = buf[0..line_end];
    var parts = std.mem.tokenizeScalar(u8, line, ' ');
    _ = parts.next() orelse return;
    const path_full = parts.next() orelse return;
    const q = std.mem.indexOfScalar(u8, path_full, '?') orelse path_full.len;
    const path = path_full[0..q];
    const query_str = if (q < path_full.len) path_full[q + 1 ..] else "";

    const query = parseQuery(arena, query_str) catch {
        const body = errBody(arena, "请求参数错误") catch return;
        sendBody(conn, body);
        return;
    };
    const body = route(state, arena, path, query) catch |err| blk: {
        std.debug.print("media: route {s} error {s}\n", .{ path, @errorName(err) });
        break :blk errBody(arena, "内部错误") catch return;
    };
    sendBody(conn, body);
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    var state = State{
        .allocator = allocator,
        .ne = CookieJar.init(allocator),
        .bili = CookieJar.init(allocator),
    };
    defer {
        stopVideoPipeline(&state);
        state.ne.deinit();
        state.bili.deinit();
        if (state.ne_nickname) |s| allocator.free(s);
        if (state.ne_chain_id) |s| allocator.free(s);
        if (state.bili_uname) |s| allocator.free(s);
        if (state.bili_mid) |s| allocator.free(s);
        if (state.bili_wbi_img) |s| allocator.free(s);
        if (state.bili_wbi_sub) |s| allocator.free(s);
    }
    state.ne.load(NE_COOKIE_FILE);
    state.bili.load(BILI_COOKIE_FILE);

    const address = try std.net.Address.parseIp4("127.0.0.1", 8766);
    var server = try address.listen(.{ .reuse_address = true });
    defer server.deinit();
    std.debug.print("media_server listening on 127.0.0.1:8766\n", .{});

    while (true) {
        const conn = server.accept() catch |err| {
            std.debug.print("media: accept failed {s}\n", .{@errorName(err)});
            continue;
        };
        var arena = std.heap.ArenaAllocator.init(allocator);
        defer arena.deinit();
        handleConnection(&state, conn, arena.allocator());
        conn.stream.close();
    }
}
