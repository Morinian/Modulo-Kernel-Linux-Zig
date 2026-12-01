#!/bin/sh
# Gera evidencias REAIS da VM, sem forjar resultados.
set -eu
cd "$(dirname "$0")/.."

if [ "$(id -u)" -ne 0 ]; then
    echo 'Execute como root: su -c "./tests/registrar_evidencias.sh"' >&2
    exit 1
fi
mkdir -p docs/evidencias
arquivo="docs/evidencias/execucao-$(date +%Y%m%d-%H%M%S).log"

echo "Gravando em $arquivo"
exec >"$arquivo" 2>&1

echo 'Projeto Módulo Kernel Zig - evidências geradas pela máquina de testes'
    date -u
    printf '\n==== SISTEMA ====\n'
    uname -a
    cat /etc/os-release
    zig version
    printf '\n==== MAKE / TESTES ABI E ZIG ====\n'
    make clean
    make all
    make teste-abi
    make teste-unitario
    printf '\n==== INSPECAO OBJETOS ====\n'
    file kernel/zigcalc_core.o kernel/zigcalc.ko zigcalc
    modinfo kernel/zigcalc.ko
    printf '\n==== INTEGRACAO ====\n'
    ./tests/test.sh
    printf '\n==== STRACE ====\n'
    insmod kernel/zigcalc.ko
    trap 'rmmod zigcalc 2>/dev/null || true' EXIT HUP INT TERM
    contador=0
    while [ ! -c /dev/zigcalc ] && [ "$contador" -lt 6 ]; do
        sleep 1
        contador=$((contador + 1))
    done
    strace -e trace=open,openat,ioctl,close ./zigcalc soma 10 20
    rmmod zigcalc
    trap - EXIT HUP INT TERM
    printf '\n==== DMESG ====\n'
    dmesg | tail -n 35
    printf '\n==== FIM ====\n'
echo "Evidencias concluídas: $arquivo"
