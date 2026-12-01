const std = @import("std");
const linux = std.os.linux;

const ZigCalcReq = extern struct {
    a: i32,
    b: i32,
    resultado: i32,
};

fn iowr(magic: u8, nr: u8, comptime T: type) u32 {
    const dir: u32 = 3;
    const tamanho: u32 = @sizeOf(T);
    return (dir << 30) | (tamanho << 16) | (@as(u32, magic) << 8) | @as(u32, nr);
}

const ZIGCALC_IOC_SOMA = iowr('Z', 1, ZigCalcReq);
const ZIGCALC_IOC_SUB = iowr('Z', 2, ZigCalcReq);
const ZIGCALC_IOC_MULT = iowr('Z', 3, ZigCalcReq);
const ZIGCALC_IOC_DIV = iowr('Z', 4, ZigCalcReq);

fn escreverSaida(mensagem: []const u8) void {
    _ = linux.write(1, mensagem.ptr, mensagem.len);
}

fn escreverErro(mensagem: []const u8) void {
    _ = linux.write(2, mensagem.ptr, mensagem.len);
}

fn abrirDispositivo() ?i32 {
    const retorno = linux.open("/dev/zigcalc", .{ .ACCMODE = .RDWR }, 0);
    const valor: isize = @bitCast(retorno);
    if (valor < 0) {
        escreverErro("Erro: nao foi possivel abrir /dev/zigcalc\n");
        return null;
    }
    return @intCast(valor);
}

fn verificarErroIoctl(retorno: usize) u8 {
    const valor: isize = @bitCast(retorno);
    const numeroErro = -valor;
    switch (numeroErro) {
        33 => escreverErro("Erro: divisao por zero (EDOM)\n"),
        34 => escreverErro("Erro: transbordamento aritmetico (ERANGE)\n"),
        25 => escreverErro("Erro: comando desconhecido (ENOTTY)\n"),
        14 => escreverErro("Erro: ponteiro invalido (EFAULT)\n"),
        else => escreverErro("Erro: falha na chamada ioctl\n"),
    }
    return 1;
}

fn executarTesteIoctl(argumento: []const u8) u8 {
    const fd = abrirDispositivo() orelse return 1;
    defer _ = linux.close(fd);

    var requisicao = ZigCalcReq{ .a = 1, .b = 1, .resultado = 0 };
    var comando: u32 = ZIGCALC_IOC_SOMA;
    var endereco: usize = @intFromPtr(&requisicao);

    if (std.mem.eql(u8, argumento, "--test-efault")) {
        endereco = 0;
    } else if (std.mem.eql(u8, argumento, "--test-enotty")) {
        comando = 0xdeadbeef;
    } else {
        escreverErro("Erro: modo de teste desconhecido\n");
        return 1;
    }

    const retorno = linux.ioctl(fd, comando, endereco);
    const valor: isize = @bitCast(retorno);
    if (valor < 0) return verificarErroIoctl(retorno);
    escreverErro("Erro: comando de teste deveria ter falhado\n");
    return 1;
}

fn mostrarUso() u8 {
    escreverErro("Uso: ./zigcalc <soma|sub|mult|div> <a> <b>\n");
    return 1;
}

pub fn main(init: std.process.Init.Minimal) u8 {
    var argumentos = init.args.iterate();
    _ = argumentos.next();

    const operacao = argumentos.next() orelse return mostrarUso();
    const primeiro = argumentos.next();

    if (primeiro == null) {
        if (std.mem.eql(u8, operacao, "--test-efault") or
            std.mem.eql(u8, operacao, "--test-enotty"))
        {
            return executarTesteIoctl(operacao);
        }
        return mostrarUso();
    }

    const segundo = argumentos.next() orelse return mostrarUso();
    if (argumentos.next() != null) return mostrarUso();

    const comando: u32 = if (std.mem.eql(u8, operacao, "soma"))
        ZIGCALC_IOC_SOMA
    else if (std.mem.eql(u8, operacao, "sub"))
        ZIGCALC_IOC_SUB
    else if (std.mem.eql(u8, operacao, "mult"))
        ZIGCALC_IOC_MULT
    else if (std.mem.eql(u8, operacao, "div"))
        ZIGCALC_IOC_DIV
    else {
        escreverErro("Erro: operacao desconhecida\n");
        return 1;
    };

    const a = std.fmt.parseInt(i32, primeiro.?, 10) catch {
        escreverErro("Erro: operando a invalido para i32\n");
        return 1;
    };
    const b = std.fmt.parseInt(i32, segundo, 10) catch {
        escreverErro("Erro: operando b invalido para i32\n");
        return 1;
    };

    const fd = abrirDispositivo() orelse return 1;
    defer _ = linux.close(fd);

    var requisicao = ZigCalcReq{ .a = a, .b = b, .resultado = 0 };
    const retorno = linux.ioctl(fd, comando, @intFromPtr(&requisicao));
    const valor: isize = @bitCast(retorno);
    if (valor < 0) return verificarErroIoctl(retorno);

    var buffer: [64]u8 = undefined;
    const mensagem = std.fmt.bufPrint(&buffer, "Resultado: {d}\n", .{requisicao.resultado}) catch return 1;
    escreverSaida(mensagem);
    return 0;
}
