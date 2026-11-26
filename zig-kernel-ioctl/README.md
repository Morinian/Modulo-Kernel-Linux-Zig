# zig-kernel-ioctl — /dev/zigcalc

Módulo carregável do kernel Linux (`zigcalc.ko`) com cálculo aritmético **realizado em Zig 0.16.0**, ponte mínima de integração escrita em C e comunicação pelo dispositivo de caractere `/dev/zigcalc` usando `ioctl(2)`.

Equipe: Paula Martins, Eric Donato e Matheus Batista.

## Organização

```text
zig-kernel-ioctl/
├── Makefile
├── client/main.zig             # cliente que abre /dev/zigcalc e usa ioctl
├── kernel/
│   ├── Kbuild                  # compila o objeto Zig junto ao módulo C
│   ├── zigcalc.zig             # cálculos e validações; inclui testes Zig
│   ├── zigcalc_glue.c          # registro, file_operations, ioctl e limpeza
│   └── zigcalc_ioctl.h         # ABI C de 12 bytes + comandos _IOWR
├── tests/
│   ├── test.sh                 # integração (root, VM)
│   ├── test_abi.c              # compara o contrato ioctl em C
│   └── registrar_evidencias.sh # execução real, logs e strace na VM
└── docs/
    ├── relatorio.md           # fonte editável do relatório
    ├── relatorio.pdf          # versão para entrega (sem evidências reais)
    ├── checklist_entrega.md
    └── evidencias/            # armazenar logs reais da VM
```

## Requisitos e ambiente

- Linux x86_64 em **máquina virtual de testes**, preferencialmente Alpine Linux.
- Zig versão **exatamente 0.16.0** (`zig version`). Instale pelo gerenciador `mise` ou pelo site oficial, se necessário.
- Headers do kernel correspondentes a **`uname -r`**, GNU Make, compilador C, `kmod`, `strace`, `file`.
- Permissão de administrador para inserir/remover o módulo e acessar os logs do kernel.

No Alpine Linux, se a VM realmente utiliza o kernel `linux-virt`, rode:

```sh
su -c 'apk update && apk add build-base make kmod strace file git linux-virt-dev'
uname -r
ls -ld /lib/modules/$(uname -r)/build
zig version
```

**Importante:** se o kernel for `linux-lts`, `linux-edge` ou outro, instale o pacote de desenvolvimento correspondente; `linux-virt-dev` não é universal. Se `uname -r` e a árvore de headers divergirem, ajuste o ambiente antes de compilar. O alvo Zig usa `x86_64-freestanding-none`, modo de código do kernel e `-mno-red-zone`; **não** foi preparado para ARM ou outras arquiteturas.

## Compilar

Abra um terminal na pasta `zig-kernel-ioctl/`:

```sh
make all                # kernel/zigcalc.ko e ./zigcalc
make teste-abi          # contrato C do ioctl, sem root
make teste-unitario     # operações Zig, sem inserir o módulo
```

Se a árvore de headers estiver fora do padrão:

```sh
make KDIR=/caminho/para/headers
```

## Carregar e usar

```sh
su -c 'insmod kernel/zigcalc.ko'
lsmod | grep zigcalc
ls -l /dev/zigcalc
./zigcalc soma 10 20
./zigcalc sub 50 15
./zigcalc mult 7 8
./zigcalc div 100 4
./zigcalc div 10 0       # erro EDOM, intencional
su -c 'rmmod zigcalc'
```

O nó `/dev/zigcalc` é normalmente criado pelo gerenciador de dispositivos (mdev/udev), como resposta ao `device_create`. Se não surgir, verifique mdev/udev, classe, major/minor e mensagens de `dmesg`; não presuma criação manual.

## Testes de integração e evidências

**Execute apenas dentro de VM apropriada e com o módulo compilado para o kernel em execução.**

```sh
su -c './tests/test.sh'
su -c './tests/registrar_evidencias.sh'
```

`test.sh` confirma as quatro operações, números negativos, erros **EDOM / ERANGE / ENOTTY / EFAULT**, validação da entrada, 20 processos clientes em paralelo e descarregamento. Usa `trap` para tentar descarregar seu próprio módulo após falha.

`registrar_evidencias.sh` executa compilação/testes e salva registros em `docs/evidencias/execucao-AAAAMMDD-HHMMSS.log`. A coleta também roda `strace` e `dmesg`. Os logs precisam ser **produzidos na VM real**; não há logs de exemplo apresentados como evidência.

Para investigar manualmente a syscall:

```sh
su -c 'insmod kernel/zigcalc.ko'
strace -e trace=open,openat,ioctl,close ./zigcalc soma 10 20
su -c 'rmmod zigcalc'
```

`ioctl` deverá usar o request C/Zig `0xc00c5a01` para soma; o número do descritor e os endereços dependem da execução. A saída efetiva só poderá ser afirmada após realizar o teste.

## API e códigos de erro

| Operação | Comando | Resultado esperado |
|---|---|---|
| `soma a b` | `0xc00c5a01` | a + b |
| `sub a b` | `0xc00c5a02` | a - b |
| `mult a b` | `0xc00c5a03` | a * b |
| `div a b` | `0xc00c5a04` | truncamento para zero |

O contrato usa três `i32` (`a`, `b`, `resultado`) somando 12 bytes. Resultados fora do intervalo `i32` causam `-ERANGE`, divisão por zero causa `-EDOM`, comandos inválidos causam `-ENOTTY`, e acessos inválidos à memória do processo causam `-EFAULT`.

## Limitações e validação pendente

- **Não foram executados aqui `zig build`, `insmod` nem testes reais de kernel**, pois o ambiente de autoria não possui Zig 0.16.0 nem headers do kernel da VM.
- O arquivo `docs/relatorio.pdf` é um **relatório técnico preliminar**, sem inventar saídas de testes. As 20 respostas incluídas são de tópicos correlatos, e precisam ser confrontadas com o enunciado original indisponível nesta revisão.
- Ainda é necessário executar os scripts na VM, revisar os logs e incluir evidências reais na versão final enviada ao professor.

Referências: [Linux Kbuild](https://docs.kernel.org/kbuild/makefiles.html), [módulos externos](https://docs.kernel.org/kbuild/modules.html), [convenção ioctl](https://docs.kernel.org/userspace-api/ioctl/ioctl-number.html), [Zig 0.16.0](https://ziglang.org/download/0.16.0/release-notes.html).
