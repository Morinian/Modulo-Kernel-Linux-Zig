#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/fs.h>
#include <linux/cdev.h>
#include <linux/device.h>
#include <linux/errno.h>
#include <linux/uaccess.h>
#include "zigcalc_ioctl.h"

#define NOME_DISPOSITIVO "zigcalc"
#define NOME_CLASSE "zigcalc_cls"

extern long zig_processar_ioctl(unsigned int cmd, struct zigcalc_req *req);

static dev_t numero_dispositivo;
static struct cdev dispositivo_caractere;
static struct class *classe_dispositivo;

static int zigcalc_abrir(struct inode *inode, struct file *arquivo)
{
    (void)inode;
    (void)arquivo;
    return 0;
}

static int zigcalc_fechar(struct inode *inode, struct file *arquivo)
{
    (void)inode;
    (void)arquivo;
    return 0;
}

static long zigcalc_ioctl(struct file *arquivo, unsigned int comando,
                          unsigned long argumento)
{
    struct zigcalc_req requisicao;
    long retorno;

    (void)arquivo;

    if (_IOC_TYPE(comando) != ZIGCALC_MAGIC ||
        _IOC_NR(comando) < 1 || _IOC_NR(comando) > 4 ||
        _IOC_SIZE(comando) != sizeof(requisicao) ||
        _IOC_DIR(comando) != (_IOC_READ | _IOC_WRITE))
        return -ENOTTY;

    if (copy_from_user(&requisicao, (void __user *)argumento,
                       sizeof(requisicao)))
        return -EFAULT;

    retorno = zig_processar_ioctl(comando, &requisicao);
    if (retorno < 0)
        return retorno;

    if (copy_to_user((void __user *)argumento, &requisicao,
                     sizeof(requisicao)))
        return -EFAULT;

    return 0;
}

static const struct file_operations operacoes_arquivo = {
    .owner = THIS_MODULE,
    .open = zigcalc_abrir,
    .release = zigcalc_fechar,
    .unlocked_ioctl = zigcalc_ioctl,
};

static int __init zigcalc_iniciar(void)
{
    int retorno;
    struct device *dispositivo;

    retorno = alloc_chrdev_region(&numero_dispositivo, 0, 1,
                                  NOME_DISPOSITIVO);
    if (retorno < 0) {
        pr_err("zigcalc: falha ao alocar major/minor (%d)\n", retorno);
        return retorno;
    }

    cdev_init(&dispositivo_caractere, &operacoes_arquivo);
    dispositivo_caractere.owner = THIS_MODULE;
    retorno = cdev_add(&dispositivo_caractere, numero_dispositivo, 1);
    if (retorno < 0) {
        pr_err("zigcalc: falha no cdev_add (%d)\n", retorno);
        goto liberar_numero;
    }

    classe_dispositivo = class_create(NOME_CLASSE);
    if (IS_ERR(classe_dispositivo)) {
        retorno = PTR_ERR(classe_dispositivo);
        pr_err("zigcalc: falha no class_create (%d)\n", retorno);
        goto remover_cdev;
    }

    dispositivo = device_create(classe_dispositivo, NULL,
                                 numero_dispositivo, NULL,
                                 NOME_DISPOSITIVO);
    if (IS_ERR(dispositivo)) {
        retorno = PTR_ERR(dispositivo);
        pr_err("zigcalc: falha no device_create (%d)\n", retorno);
        goto destruir_classe;
    }

    pr_info("zigcalc: modulo carregado (major=%d, minor=%d)\n",
            MAJOR(numero_dispositivo), MINOR(numero_dispositivo));
    return 0;

destruir_classe:
    class_destroy(classe_dispositivo);
remover_cdev:
    cdev_del(&dispositivo_caractere);
liberar_numero:
    unregister_chrdev_region(numero_dispositivo, 1);
    return retorno;
}

static void __exit zigcalc_encerrar(void)
{
    device_destroy(classe_dispositivo, numero_dispositivo);
    class_destroy(classe_dispositivo);
    cdev_del(&dispositivo_caractere);
    unregister_chrdev_region(numero_dispositivo, 1);
    pr_info("zigcalc: modulo descarregado e recursos liberados\n");
}

module_init(zigcalc_iniciar);
module_exit(zigcalc_encerrar);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Eric Donato, Matheus Batista, Paula Martins");
MODULE_DESCRIPTION("Calculadora em Zig 0.16.0 no Kernel Linux via ioctl");
