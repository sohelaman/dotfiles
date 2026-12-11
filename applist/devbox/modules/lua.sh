DESC="Lua 5.4 + luarocks"
DEPS="base"
mod_install() {
  install_group "Lua" lua5.4 liblua5.4-dev luarocks
  # luarocks pulls in lua5.1, which would otherwise win the `lua` alternative
  "${SUDO[@]}" update-alternatives --set lua-interpreter /usr/bin/lua5.4 >/dev/null || true
  "${SUDO[@]}" update-alternatives --set lua-compiler /usr/bin/luac5.4 >/dev/null || true
}
