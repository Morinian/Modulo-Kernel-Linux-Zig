#!/bin/sh
# Testes de integracao; executar dentro de VM controlada como root.
set -eu

cd "$(dirname "$0")/.."

if [ "$(id -u)" -ne 0 ]; then
    echo 'Erro: execute como root: su -c "./tests/test.sh"' >&2
    exit 1
fi
if [ ! -f kernel/zigcalc.ko ] || [ ! -x ./zigcalc ]; then
    echo 'Erro: execute make antes dos testes.' >&2
    exit 1
fi
if lsmod | grep -q '^zigcalc '; then
    echo 'Erro: modulo zigcalc ja carregado; descarregue antes do teste.' >&2
    exit 1
fi

pasta_temporaria=$(mktemp -d)
modulo_carregado=0
limpar() {
    if [ "$modulo_carregado" -eq 1 ]; then
        rmmod zigcalc || true
    fi
    rm -rf "$pasta_temporaria"
}
trap limpar EXIT HUP INT TERM

verificar_resultado() {
    esperado=$1
    shift
    obtido=$("$@")
    if [ "$obtido" != "Resultado: $esperado" ]; then
        echo "[FALHA] $*: esperado 'Resultado: $esperado', recebido '$obtido'" >&2
        exit 1
    fi
    echo "[OK] $* -> $esperado"
}

verificar_erro() {
    esperado=$1
    shift
    if "$@" >"$pasta_temporaria/saida" 2>"$pasta_temporaria/erro"; then
        echo "[FALHA] $*: deveria retornar erro $esperado" >&2
        exit 1
    fi
    if ! grep -Fq "$esperado" "$pasta_temporaria/erro"; then
        echo "[FALHA] $*: esperado $esperado; erro real: $(cat "$pasta_temporaria/erro")" >&2
        exit 1
    fi
    echo "[OK] $* -> $esperado"
}

echo '=== 1. Insmod, lsmod e criacao do dispositivo ==='
insmod kernel/zigcalc.ko
modulo_carregado=1
lsmod | grep '^zigcalc '
contador=0
while [ ! -c /dev/zigcalc ] && [ "$contador" -lt 6 ]; do
    sleep 1
    contador=$((contador + 1))
done
if [ ! -c /dev/zigcalc ]; then
    echo '[FALHA] /dev/zigcalc nao apareceu; confira mdev/udev.' >&2
    exit 1
fi
ls -l /dev/zigcalc

echo '=== 2. Operacoes ==='
verificar_resultado 30 ./zigcalc soma 10 20
verificar_resultado 35 ./zigcalc sub 50 15
verificar_resultado 56 ./zigcalc mult 7 8
verificar_resultado 25 ./zigcalc div 100 4
verificar_resultado -10 ./zigcalc soma -15 5
verificar_resultado -2147483648 ./zigcalc soma -2147483648 0

echo '=== 3. Erros e argumentos ==='
verificar_erro EDOM ./zigcalc div 10 0
verificar_erro ERANGE ./zigcalc soma 2147483647 1
verificar_erro ERANGE ./zigcalc sub -2147483648 1
verificar_erro ERANGE ./zigcalc mult 100000 100000
verificar_erro ERANGE ./zigcalc div -2147483648 -1
verificar_erro ENOTTY ./zigcalc --test-enotty
verificar_erro EFAULT ./zigcalc --test-efault
verificar_erro 'operando a invalido' ./zigcalc soma xyz 2
verificar_erro 'operacao desconhecida' ./zigcalc potencia 1 2
verificar_erro 'Uso:' ./zigcalc soma 1

echo '=== 4. Vinte clientes simultaneos ==='
indice=1
while [ "$indice" -le 20 ]; do
    ./zigcalc soma "$indice" 100 > "$pasta_temporaria/conc_$indice" &
    indice=$((indice + 1))
done
wait
indice=1
while [ "$indice" -le 20 ]; do
    esperado="Resultado: $((indice + 100))"
    obtido=$(cat "$pasta_temporaria/conc_$indice")
    if [ "$obtido" != "$esperado" ]; then
        echo "[FALHA] concorrencia $indice" >&2
        exit 1
    fi
    indice=$((indice + 1))
done
echo '[OK] Vinte resultados corretos em execucao concorrente'

echo '=== 5. Remocao e log do kernel ==='
rmmod zigcalc
modulo_carregado=0
if lsmod | grep -q '^zigcalc '; then
    echo '[FALHA] modulo ainda carregado.' >&2
    exit 1
fi
if dmesg | tail -n 80 | grep -q 'zigcalc: modulo descarregado'; then
    echo '[OK] modulo descarregado e mensagem encontrada em dmesg'
else
    echo '[AVISO] mensagem de descarregamento nao encontrada em dmesg'
fi

echo '=== TODOS OS TESTES DE INTEGRACAO PASSARAM ==='
