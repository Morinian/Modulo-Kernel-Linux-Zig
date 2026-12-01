#ifndef ZIGCALC_IOCTL_H
#define ZIGCALC_IOCTL_H

#ifdef __KERNEL__
#include <linux/ioctl.h>
#include <linux/types.h>
typedef __s32 zigcalc_s32;
#else
#include <sys/ioctl.h>
#include <stdint.h>
typedef int32_t zigcalc_s32;
#endif

/* Contrato de 12 bytes compartilhado entre kernel e cliente (i32 x 3). */
struct zigcalc_req {
    zigcalc_s32 a;
    zigcalc_s32 b;
    zigcalc_s32 resultado;
};

#define ZIGCALC_MAGIC 'Z'
#define ZIGCALC_IOC_SOMA _IOWR(ZIGCALC_MAGIC, 1, struct zigcalc_req)
#define ZIGCALC_IOC_SUB  _IOWR(ZIGCALC_MAGIC, 2, struct zigcalc_req)
#define ZIGCALC_IOC_MULT _IOWR(ZIGCALC_MAGIC, 3, struct zigcalc_req)
#define ZIGCALC_IOC_DIV  _IOWR(ZIGCALC_MAGIC, 4, struct zigcalc_req)

#endif /* ZIGCALC_IOCTL_H */
