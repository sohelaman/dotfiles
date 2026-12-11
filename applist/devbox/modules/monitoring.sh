DESC="htop btop nvtop bmon nethogs iotop sysstat"
DEPS="base"
mod_install() { install_group "Monitoring tools" htop btop nvtop bmon nethogs iotop-c sysstat; }
