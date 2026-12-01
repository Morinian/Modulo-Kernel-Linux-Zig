# Compilação de módulo externo do Linux + cliente Zig 0.16.0.
# Usar a árvore de headers EXATAMENTE correspondente a `uname -r`.
KDIR ?= /lib/modules/$(shell uname -r)/build
ZIG ?= zig
CC ?= cc

.PHONY: all modulo cliente teste-unitario teste-abi testes clean verificar-ambiente module client

all: modulo cliente

verificar-ambiente:
	@command -v $(ZIG) >/dev/null 2>&1 || { echo 'Erro: Zig nao encontrado em PATH.' >&2; exit 1; }
	@$(ZIG) version | grep -x '0.16.0' >/dev/null || { echo 'Erro: usar Zig 0.16.0.' >&2; exit 1; }

modulo: verificar-ambiente
	@test -d "$(KDIR)" || { echo "Erro: headers do kernel nao encontrados em $(KDIR)" >&2; exit 1; }
	$(MAKE) -C "$(KDIR)" M="$(CURDIR)/kernel" ZIG="$(ZIG)" modules

cliente: verificar-ambiente
	$(ZIG) build-exe client/main.zig -O ReleaseSafe -femit-bin=zigcalc

module: modulo
client: cliente

teste-unitario: verificar-ambiente
	$(ZIG) test kernel/zigcalc.zig -O ReleaseSafe

teste-abi:
	@mkdir -p .cache
	$(CC) -std=c11 -Wall -Wextra -Werror -Ikernel tests/test_abi.c -o .cache/test_abi
	./.cache/test_abi

testes: all teste-unitario teste-abi
	@echo 'Para testes de integração, executar como root: ./tests/test.sh'

clean:
	@if test -d "$(KDIR)"; then $(MAKE) -C "$(KDIR)" M="$(CURDIR)/kernel" clean; fi
	rm -rf zigcalc .cache zigcalc.o zigcalc.o.o
