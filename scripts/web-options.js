if (new URLSearchParams(window.location.search).has('uncapped')) {
  Module.preRun = [].concat(Module.preRun || [], function () {
    Module.ENV.FABULA_MAXFPS = '0';
  });
}
