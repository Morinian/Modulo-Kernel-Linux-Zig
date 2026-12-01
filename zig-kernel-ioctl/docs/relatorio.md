# Módulo de Kernel Linux em Zig 0.16.0

**Projeto acadêmico — Sistemas Operacionais**  
**Equipe:** Paula Martins, Eric Donato e Matheus Batista  
**Repositório:** https://github.com/Morinian/Modulo-Kernel-Linux-Zig/tree/zig-kernel-ioctl  
**Data de revisão:** 25/11/2026  
**Estado do documento:** relatório técnico preliminar; testes na VM e conferência do questionário original pendentes.

## 1. Resumo

Este trabalho implementa um módulo de kernel Linux denominado `zigcalc.ko`. Seu objetivo é fornecer uma calculadora de inteiros sinalizados de 32 bits, com operações de soma, subtração, multiplicação e divisão executadas em Zig 0.16.0. A interface de entrada e saída é um dispositivo de caractere (`/dev/zigcalc`) e comandos `ioctl`. A estrutura de registro e as operações de troca de dados entre o processo e o kernel ficam em uma camada mínima em C; a lógica matemática e a escolha da operação são implementadas em Zig. O projeto inclui cliente Zig, testes unitários, teste de compatibilidade ABI, casos de integração, concorrência e scripts de coleta de evidências.

**Limitação factual:** a sessão de preparação não teve acesso à VM Alpine, ao compilador Zig 0.16.0 ou aos headers do kernel; portanto, **não** há comprovação aqui de compilação do `.ko`, carregamento, resultados de `strace`, `dmesg` ou execução dos 20 clientes. O teste de compatibilidade ABI em C foi executado e passou no ambiente de preparação.

## 2. Objetivos e escopo

1. Investigar a integração entre código em espaço de usuário e espaço de kernel.
2. Criar dispositivo de caractere com major/minor, operações de arquivo e `ioctl`.
3. Usar Zig para realizar as quatro operações aritméticas em espaço de kernel.
4. Manter contrato de dados estável entre C/Zig (`extern struct`, três `i32`).
5. Tratar erros corretamente sem retornar resultados aritméticos inválidos.
6. Prover processo reprodutível de compilação, teste e inspeção.

Escopo da solução: Linux x86_64, interfaces ABI específicas do projeto, sem suporte a ARM nem compatibilidade com outras arquiteturas definida nesta revisão.

## 3. Arquitetura do sistema

```text
Usuário: ./zigcalc soma 10 20
            |
            | open("/dev/zigcalc")
            | ioctl(fd, ZIGCALC_IOC_SOMA, &req)
            v
Kernel: file_operations.unlocked_ioctl
            |
            | validar comando, direção, tamanho
            | copy_from_user(&req, ...)
            v
         zig_processar_ioctl()   [Zig]
            |
            | zig_soma()/zig_sub()/zig_mult()/zig_div()
            | retorno 0 ou errno negativo
            v
Kernel: copy_to_user(..., &req)
            |
            v
Usuário: Resultado: 30 / ou código de erro
```

`kernel/zigcalc_glue.c` implementa `module_init`, `module_exit`, `alloc_chrdev_region`, `cdev_init`, `cdev_add`, `class_create`, `device_create`, `file_operations` e troca de dados com `copy_from_user`/`copy_to_user`. `kernel/zigcalc.zig` exporta funções C-ABI, executa os cálculos e retorna códigos de erro. `client/main.zig` não faz contas localmente: abre o dispositivo e envia os argumentos via `ioctl`.

## 4. Contrato de dados e comandos

A estrutura de requisição tem três campos assinados de 32 bits: `a`, `b` e `resultado`. Tamanho: 12 bytes. As constantes são montadas pelo macro `_IOWR('Z', n, struct zigcalc_req)` em C e por expressão equivalente em Zig. Para Linux x86_64:

| Operação | Número `_IOC_NR` | Comando `ioctl` | Exemplo |
|---|---:|---|---|
| soma | 1 | `0xc00c5a01` | 10 + 20 = 30 |
| subtração | 2 | `0xc00c5a02` | 50 - 15 = 35 |
| multiplicação | 3 | `0xc00c5a03` | 7 x 8 = 56 |
| divisão | 4 | `0xc00c5a04` | 100 / 4 = 25 |

Erros: `-EDOM` para divisão por zero; `-ERANGE` para transbordamento; `-ENOTTY` para comando inválido; `-EFAULT` para falha de acesso à memória de usuário. A divisão usa truncamento em direção a zero e verifica explicitamente o caso `INT32_MIN / -1`.

## 5. Compilação e requisitos do ambiente

O arquivo `Makefile` coordena a compilação do módulo (`make -C /lib/modules/$(uname -r)/build M=... modules`) e do cliente (`zig build-exe`). O `kernel/Kbuild` define um módulo composto por `zigcalc_glue.o` e `zigcalc_core.o`. O objeto Zig é produzido com `zig build-obj` e regra Kbuild de `if_changed`, para que o próprio Kbuild rastreie dependências e comandos.

A compilação Zig do objeto do kernel usa alvo `x86_64-freestanding-none`, `-mcmodel=kernel`, `-mno-red-zone`, sem stack check, sem unwind tables e em modo de thread única. A solução separa claramente ABI C da lógica Zig. As flags e o objeto resultante precisam ser verificados na VM antes do carregamento.

Para Alpine com kernel `linux-virt`, os pacotes típicos são `build-base`, `make`, `kmod`, `strace`, `file`, `git` e `linux-virt-dev`. Caso o kernel em execução seja outro, é indispensável instalar os headers da variante correspondente.

## 6. Plano de execução e coleta de evidências

**ATENÇÃO: os itens abaixo são procedimentos a realizar na VM, não registros de resultados observados.**

```sh
cd zig-kernel-ioctl
uname -r
zig version
ls -ld /lib/modules/$(uname -r)/build
make clean
make all
make teste-abi
make teste-unitario
su -c './tests/test.sh'
su -c './tests/registrar_evidencias.sh'
```

A execução precisa produzir: versão do kernel e Zig, logs de compilação, `modinfo`, `lsmod` com o módulo carregado, presença de `/dev/zigcalc`, saídas dos quatro cálculos, códigos de erro, validação de 20 clientes simultâneos, `strace` mostrando a chamada `ioctl`, `dmesg` com carga/remoção e confirmação de descarregamento.

### Matriz de testes e estado

| Caso | Entrada / propósito | Resultado esperado | Estado |
|---|---|---|---|
| ABI C | 12 bytes e 4 códigos ioctl | `[OK]` | Validado no ambiente de preparação |
| Soma | `soma 10 20` | 30 | Pendente VM |
| Subtração | `sub 50 15` | 35 | Pendente VM |
| Multiplicação | `mult 7 8` | 56 | Pendente VM |
| Divisão | `div 100 4` | 25 | Pendente VM |
| Divisão por zero | `div 10 0` | `EDOM` | Pendente VM |
| Overflow | `soma 2147483647 1` | `ERANGE` | Pendente VM |
| Comando inválido | `--test-enotty` | `ENOTTY` | Pendente VM |
| Ponteiro inválido | `--test-efault` | `EFAULT` | Pendente VM |
| Concorrência | 20 clientes | todos os resultados corretos | Pendente VM |
| Carregamento/remoção | `insmod` e `rmmod` | sem módulo residual | Pendente VM |
| Rastreamento | `strace` | open/ioctl/close | Pendente VM |

### Modelo de evidência a preencher após executar

- Versão do kernel observada: **[PREENCHER NA VM]**.
- Versão do Zig observada: **[PREENCHER NA VM]**.
- Saída de compilação (`make`): **[ANEXAR LOG REAL]**.
- Saída `modinfo`, `lsmod`, `/dev/zigcalc`: **[ANEXAR LOG REAL]**.
- Execução de `tests/test.sh`: **[ANEXAR LOG REAL]**.
- Linha `strace ... ioctl(...)`: **[ANEXAR LINHA REAL]**.
- Trechos relevantes de `dmesg`: **[ANEXAR LOG REAL]**.

## 7. Vinte perguntas técnicas e respostas para revisão

**Nota metodológica:** o site do enunciado da atividade ficou inacessível na sessão de revisão; as 20 questões abaixo cobrem os temas do trabalho, mas **não devem ser apresentadas como transcrição literal das 20 questões do professor**. Comparar com o enunciado original e ajustar antes da entrega final.

### 1. O que é o kernel Linux?
O kernel é o componente privilegiado do sistema operacional que gerencia memória, escalonamento, dispositivos e interfaces de chamadas de sistema. O código de um módulo executa com privilégios do kernel, motivo pelo qual erros podem afetar toda a máquina.

### 2. O que é um módulo carregável (`.ko`)?
É um objeto binário carregado dinamicamente no kernel, sem recompilar ou reinicializar todo o sistema em condições normais. `insmod` o carrega, `lsmod` o lista, `modinfo` inspeciona metadados, e `rmmod` o remove.

### 3. Qual a diferença entre espaço de usuário e espaço de kernel?
O espaço de usuário tem acesso limitado à memória e aos recursos do sistema; serviços privilegiados devem ser solicitados por chamadas de sistema. O módulo opera no espaço do kernel e não pode tratar diretamente ponteiros de usuário como ponteiros comuns.

### 4. Por que usar um dispositivo de caractere?
A interface de caractere fornece um arquivo especial, `/dev/zigcalc`, que pode ser aberto por um processo. As operações sobre esse arquivo são redirecionadas para funções do driver (`file_operations`).

### 5. O que são números major e minor?
O major identifica o driver de dispositivo; o minor distingue instâncias ou subdispositivos associados a ele. Neste projeto, `alloc_chrdev_region` atribui dinamicamente um par para uma instância.

### 6. Qual a função de `cdev_init` e `cdev_add`?
`cdev_init` associa operações de arquivo à estrutura `cdev`; `cdev_add` torna o dispositivo de caractere disponível ao VFS, permitindo o encaminhamento de operações realizadas por um processo.

### 7. Para que servem `class_create` e `device_create`?
Registram a classe e o dispositivo no modelo de dispositivos do kernel, permitindo que gerenciadores como mdev ou udev criem e administrem o nó `/dev/zigcalc`. A existência do nó deve ser comprovada na VM.

### 8. O que é `struct file_operations`?
É a tabela de callbacks do driver. Aqui contém `.open`, `.release` e `.unlocked_ioctl`; `THIS_MODULE` em `.owner` ajuda o kernel a controlar a vida útil do módulo durante o uso.

### 9. O que faz a chamada de sistema `ioctl`?
Permite enviar comandos específicos do dispositivo, além das operações tradicionais `read` e `write`. O processo passa um descritor, código de operação e um argumento, neste caso o endereço de uma estrutura de dados.

### 10. Como são construídos os comandos `_IOWR`?
O macro codifica direção de transferência, tipo/magic, número do comando e tamanho da estrutura. `_IOWR` indica troca bidirecional: dados entram e o resultado é devolvido na mesma requisição.

### 11. Por que `copy_from_user` é necessária?
Porque argumentos de usuário são endereços em outro domínio de proteção; `copy_from_user` realiza cópia verificada para memória do kernel. Retorno não nulo indica falha e deve produzir `-EFAULT`.

### 12. Por que `copy_to_user` é necessária?
Ela realiza a transferência de volta para o processo, com validação de acesso à memória apontada pelo usuário. A cópia não pode ser substituída por uma atribuição direta a ponteiro de usuário.

### 13. Como o C chama as operações Zig?
As funções Zig são exportadas com `pub export` e convenção `callconv(.c)`, e a ponte C as declara com `extern`. A estrutura Zig usa `extern struct` para manter layout de memória compatível com o contrato da interface C.

### 14. Por que a struct contém `i32`, e o que é ABI?
`i32` garante largura de 32 bits para os operandos e resultado. ABI (Application Binary Interface) é o contrato binário: representação de campos, alinhamento, chamadas de função e comandos. Divergências podem corromper dados ou quebrar `ioctl`.

### 15. Qual a função de `Makefile` e `Kbuild`?
O `Makefile` externo inicia a construção pelo kernel correto e constrói o cliente Zig. `Kbuild` descreve quais objetos compõem o módulo e como gerar o objeto Zig; o mecanismo `if_changed` rastreia a linha de compilação e as dependências.

### 16. Por que o módulo evita libc e usa alvo freestanding?
Código de kernel não é um processo de usuário e não dispõe do ambiente padrão da libc. O alvo `freestanding` reduz pressupostos de execução do objeto Zig. O código não usa `printf` nem alocadores da libc no kernel.

### 17. Como os erros matemáticos são tratados?
Soma, subtração e multiplicação usam operações de overflow explícitas. Divisão verifica divisor zero e o caso `INT32_MIN/-1`. A função retorna `-ERANGE` ou `-EDOM` e não grava um resultado inválido.

### 18. O que significam `ENOTTY` e `EFAULT`?
`-ENOTTY` sinaliza comando de `ioctl` não reconhecido ou incompatível. `-EFAULT` sinaliza erro de acesso à memória do usuário, detectado nas cópias entre espaços de memória.

### 19. Como verificar o comportamento do módulo?
Executando testes unitários (cálculos e contrato), teste de ABI, casos de integração após `insmod`, teste de concorrência, conferência de `/dev/zigcalc`, inspeção com `modinfo`, `lsmod` e `dmesg`, e rastreamento de chamadas com `strace`.

### 20. Como evitar vazamentos de recursos e falhas de carga?
O módulo usa caminhos de erro para liberar major/minor, cdev e classe quando etapas intermediárias falham. Ao descarregar, destrói o dispositivo e a classe, remove o cdev e libera os números. O script de testes tenta descarregar o módulo mesmo após falhas.

## 8. Análise crítica e limitações

Pontos fortes: cálculos executados em Zig, separação de responsabilidades, validação de overflow e divisão, interface ioctl documentada, tratamento de códigos de erro, teste ABI em C e geração reprodutível de evidências. O código mantém a camada de integração em C limitada às APIs que o kernel espera.

Riscos em aberto: a compatibilidade real com os headers, com o compilador Zig 0.16.0 e com a versão do kernel da VM deve ser verificada. Um módulo usa privilégios elevados; falha de ABI, configuração incorreta do compilador ou objeto inadequado pode causar falha do kernel. A verificação das instruções e símbolos resultantes deve preceder o carregamento.

A ausência de saídas reais não é evidência de que o programa funciona ou falha; significa apenas que a validação de integração ainda não foi realizada.

## 9. Conclusão

A solução proposta atende arquiteturalmente ao objetivo de disponibilizar operações em Zig no kernel por dispositivo de caractere e `ioctl`, com um cliente de usuário, testes e documentação. A compatibilidade binária da requisição C foi validada localmente; entretanto, a entrega **somente poderá ser declarada funcional** após compilação, execução na VM, comparação das 20 questões originais e inclusão de evidências reais de testes.

## 10. Referências técnicas

1. Linux Kernel Documentation. **Building External Modules**. https://docs.kernel.org/kbuild/modules.html
2. Linux Kernel Documentation. **Linux Kernel Makefiles**. https://docs.kernel.org/kbuild/makefiles.html
3. Linux Kernel Documentation. **ioctl based interfaces**. https://docs.kernel.org/driver-api/ioctl.html
4. Linux Kernel Documentation. **Ioctl Numbers**. https://docs.kernel.org/userspace-api/ioctl/ioctl-number.html
5. Linux man-pages. **ioctl(2)**. https://man7.org/linux/man-pages/man2/ioctl.2.html
6. Zig Language. **0.16.0 Release Notes**. https://ziglang.org/download/0.16.0/release-notes.html
7. Projeto. **README e código-fonte**. https://github.com/Morinian/Modulo-Kernel-Linux-Zig/tree/zig-kernel-ioctl
