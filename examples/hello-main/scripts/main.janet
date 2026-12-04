# Phase 4 session 1 gate (docs/roadmap.md): thin main over the shared
# harness. Boots the engine, exercises the fbl.input / fbl.render
# bridge; all other namespace calls are stub-errors until their sessions.
#
# The engine binds the fbl.<ns> members at boot (no import needed at
# runtime); the import is for editor static resolution — it points at
# scripts/lib/fbl/input.janet with the generated docstrings.
(import fbl/input :as fbl.input)
(import fbl/render :as fbl.render)

# Game cfuns come from the host setup hook (examples/hello-main/main.zig).
(hello/log "boot ok")

# Bindings are data configured once through the protocol.
(fbl.input/configure {:key->action {27 :quit 32 :shoot}})

(print "hello-main boot ok: janet " janet/version)
(print (string "stats: " (fbl.render/stats)))
