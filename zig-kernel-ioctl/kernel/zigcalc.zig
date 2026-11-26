const std = @import("std");

// O objeto de kernel nao depende de libc nem de servicos de OS.
pub const panic = std.debug.simple_panic;

pub const ZigCalcReq = extern struct {
    a: i32,
    b: i32,
    resultado: i32,
};

const ENOTTY: c_long = -25;
const EDOM: c_long = -33;
const ERANGE: c_long = -34;

fn iowr(magic: u8, nr: u8, comptime T: type) u32 {
    const dir: u32 = 3; // _IOC_READ | _IOC_WRITE
    const tamanho: u32 = @sizeOf(T);
    return (dir << 30) | (tamanho << 16) | (@as(u32, magic) << 8) | @as(u32, nr);
}

const ZIGCALC_IOC_SOMA = iowr('Z', 1, ZigCalcReq);
const ZIGCALC_IOC_SUB = iowr('Z', 2, ZigCalcReq);
const ZIGCALC_IOC_MULT = iowr('Z', 3, ZigCalcReq);
const ZIGCALC_IOC_DIV = iowr('Z', 4, ZigCalcReq);

pub export fn zig_soma(a: i32, b: i32, resultado: *i32) callconv(.c) c_long {
    const conta = @addWithOverflow(a, b);
    if (conta[1] != 0) return ERANGE;
    resultado.* = conta[0];
    return 0;
}

pub export fn zig_sub(a: i32, b: i32, resultado: *i32) callconv(.c) c_long {
    const conta = @subWithOverflow(a, b);
    if (conta[1] != 0) return ERANGE;
    resultado.* = conta[0];
    return 0;
}

pub export fn zig_mult(a: i32, b: i32, resultado: *i32) callconv(.c) c_long {
    const conta = @mulWithOverflow(a, b);
    if (conta[1] != 0) return ERANGE;
    resultado.* = conta[0];
    return 0;
}

pub export fn zig_div(a: i32, b: i32, resultado: *i32) callconv(.c) c_long {
    if (b == 0) return EDOM;
    if (a == std.math.minInt(i32) and b == -1) return ERANGE;
    resultado.* = @divTrunc(a, b);
    return 0;
}

pub export fn zig_processar_ioctl(cmd: u32, req: *ZigCalcReq) callconv(.c) c_long {
    return switch (cmd) {
        ZIGCALC_IOC_SOMA => zig_soma(req.a, req.b, &req.resultado),
        ZIGCALC_IOC_SUB => zig_sub(req.a, req.b, &req.resultado),
        ZIGCALC_IOC_MULT => zig_mult(req.a, req.b, &req.resultado),
        ZIGCALC_IOC_DIV => zig_div(req.a, req.b, &req.resultado),
        else => ENOTTY,
    };
}

test "a ABI Zig tem 12 bytes e comandos ioctl esperados" {
    try std.testing.expectEqual(@as(usize, 12), @sizeOf(ZigCalcReq));
    try std.testing.expectEqual(@as(u32, 0xc00c5a01), ZIGCALC_IOC_SOMA);
    try std.testing.expectEqual(@as(u32, 0xc00c5a04), ZIGCALC_IOC_DIV);
}

test "as quatro operacoes sao calculadas em Zig" {
    var resultado: i32 = 0;
    try std.testing.expectEqual(@as(c_long, 0), zig_soma(10, 20, &resultado));
    try std.testing.expectEqual(@as(i32, 30), resultado);
    try std.testing.expectEqual(@as(c_long, 0), zig_sub(50, 15, &resultado));
    try std.testing.expectEqual(@as(i32, 35), resultado);
    try std.testing.expectEqual(@as(c_long, 0), zig_mult(7, 8, &resultado));
    try std.testing.expectEqual(@as(i32, 56), resultado);
    try std.testing.expectEqual(@as(c_long, 0), zig_div(100, 4, &resultado));
    try std.testing.expectEqual(@as(i32, 25), resultado);
}

test "tratamento explicito de divisao por zero e de transbordamento" {
    var resultado: i32 = 123;
    try std.testing.expectEqual(EDOM, zig_div(10, 0, &resultado));
    try std.testing.expectEqual(ERANGE, zig_soma(2147483647, 1, &resultado));
    try std.testing.expectEqual(ERANGE, zig_sub(-2147483648, 1, &resultado));
    try std.testing.expectEqual(ERANGE, zig_mult(100000, 100000, &resultado));
    try std.testing.expectEqual(ERANGE, zig_div(-2147483648, -1, &resultado));
    try std.testing.expectEqual(@as(i32, 123), resultado);
}

test "comando desconhecido retorna ENOTTY" {
    var req = ZigCalcReq{ .a = 1, .b = 2, .resultado = 0 };
    try std.testing.expectEqual(ENOTTY, zig_processar_ioctl(0xdeadbeef, &req));
    try std.testing.expectEqual(@as(c_long, 0), zig_processar_ioctl(ZIGCALC_IOC_SOMA, &req));
    try std.testing.expectEqual(@as(i32, 3), req.resultado);
}
