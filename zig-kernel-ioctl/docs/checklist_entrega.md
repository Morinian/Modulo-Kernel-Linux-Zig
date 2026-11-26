# Checklist de entrega — zig-kernel-ioctl

## Arquivos já preparados

- [x] Módulo de caractere /dev/zigcalc, registro/remoção e `ioctl` em C.
- [x] Quatro operações em Zig com validação de erros.
- [x] Interface ABI de 12 bytes compatível com C e Zig.
- [x] Makefile e Kbuild, com rastreamento de dependências (`if_changed`).
- [x] Cliente Zig e testes unitários das operações.
- [x] Testes de ABI e script de testes de integração/concor­rência.
- [x] Script para coletar evidências na máquina virtual.
- [x] Documentação e versão preliminar do relatório em PDF.

## A fazer obrigatoriamente na VM

- [ ] Instalar e verificar **Zig 0.16.0** (`zig version`).
- [ ] Conferir headers correspondentes a `uname -r`.
- [ ] Rodar `make clean && make all && make teste-abi && make teste-unitario` sem erros.
- [ ] Carregar com `insmod`, verificar `lsmod`, `/dev/zigcalc` e `modinfo`.
- [ ] Rodar `su -c './tests/test.sh'`, confirmando todos os casos.
- [ ] Rodar `su -c './tests/registrar_evidencias.sh'` para criar logs reais.
- [ ] Conferir rastreamento `strace` (open/openat, ioctl, close), kernel `dmesg` e remoção via `rmmod`.
- [ ] Confirmar que `lsmod` não lista o módulo após o teste.
- [ ] Anexar ao relatório os logs/capturas reais necessários.
- [ ] Confrontar as **20 questões originais do professor** com as respostas temáticas do relatório: o texto do enunciado não pôde ser recuperado nesta sessão.
- [ ] Se houver divergência, substituir as perguntas e adaptar as respostas na seção de questões.
- [ ] Regenerar `docs/relatorio.pdf` e revisar antes de enviar.
- [ ] Publicar/commitar na branch `zig-kernel-ioctl` a partir de uma conta com permissão `push`.

## Observação

Nenhum teste do módulo na VM foi marcado como concluído nesta entrega. Não usar os resultados de teste ABI em C como prova de que `zigcalc.ko` compilou ou carregou.
