{ ... }: {
  xdg.configFile."rex/init.lua" = {
    force = true;
    source = ../../files/config/rex/init.lua;
  };
}
