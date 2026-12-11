DESC="Ruby + bundler"
DEPS="base"
mod_install() { install_group "Ruby" ruby ruby-dev ruby-bundler rake; }
