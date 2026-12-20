{ ... }: {
  # Model discipline shared by omp, omo, and oc2. Each harness adapter reads
  # lib.js and the matching document from here, so one file governs every model.
  xdg.configFile."ai/discipline" = {
    force = true;
    source = ../../files/config/ai/discipline;
  };
}
