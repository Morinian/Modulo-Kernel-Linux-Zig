/* Verifica numeracao de ioctl/estrutura em usuario, sem carregar modulo. */
#include <stdio.h>
#include <stdint.h>
#include "zigcalc_ioctl.h"

int main(void)
{
    if (sizeof(struct zigcalc_req) != 12) {
        fprintf(stderr, "ABI incorreta: esperado 12 bytes, recebido %zu\n",
                sizeof(struct zigcalc_req));
        return 1;
    }
    if ((uint32_t)ZIGCALC_IOC_SOMA != UINT32_C(0xc00c5a01) ||
        (uint32_t)ZIGCALC_IOC_SUB != UINT32_C(0xc00c5a02) ||
        (uint32_t)ZIGCALC_IOC_MULT != UINT32_C(0xc00c5a03) ||
        (uint32_t)ZIGCALC_IOC_DIV != UINT32_C(0xc00c5a04)) {
        fputs("ABI incorreta: valores ioctl diferentes de Zig\n", stderr);
        return 1;
    }
    puts("[OK] Contrato de 12 bytes e quatro comandos ioctl correspondentes a Zig.");
    return 0;
}
