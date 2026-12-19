# input-demo as a pure Janet
# script over the shared host harness. Bindings, scene behavior and
# visuals are data + fbl.* calls; the Zig side is one host.run call.
#
# Controls: WASD move, right mouse button (or gamepad right trigger)
# fires, G toggles the debug grid. Harness orbit camera: left-drag
# rotates, wheel zooms.

(import fbl/input :as fbl.input)
(import fbl/scene :as fbl.scene)
(import fbl/draw :as fbl.draw)
(import fbl/render :as fbl.render)

# Bindings are data configured once through the protocol. This demo
# keeps the legacy raw raylib codes on purpose; newer scripts use the
# fbl.keys/* constants (see the other examples).
(fbl.input/configure!
  {:key->action {87 :forward 83 :back 65 :left 68 :right 71 :toggle-grid}
   :button->action {1 :fire}
   :axis-index->action {5 :fire}})

# The same bindings using the fbl.keys constants:
#
# (import fbl/keys :as fbl.keys)
#
# (fbl.input/configure!
#   {:key->action {fbl.keys/w :forward fbl.keys/s :back
#                  fbl.keys/a :left fbl.keys/d :right
#                  fbl.keys/g :toggle-grid}
#    :button->action {fbl.keys/mouse-right :fire}
#    :axis-index->action {5 :fire}})

(var speed 18)
(def shot-speed 10)
(def shot-life 1.5)
(def shot-gravity 6)

(var grid-on true)

# Module-singleton state (docs/scripting.md): one mutable bag.
(var player @{"pos" @[0 0.5 0] "dir" @[0 0 -1]})
(var shots @[])

(defn axis [pos neg]
  (+ (if (fbl.input/pressed? pos) 1 0) (if (fbl.input/pressed? neg) -1 0)))

(defn dir2 [x z]
  (let [l (math/sqrt (+ (* x x) (* z z)))]
    (if (> l 0.0001) [(/ x l) (/ z l) true] [0 0 false])))

(defn world-update [arg]
  (let [dt (arg :delta)
        p (get player "pos")
        [dx dz] [(axis :right :left) (axis :back :forward)]
        [ux uz moving] (dir2 dx dz)]
    (when moving
      (put player "dir" @[ux 0 uz])
      (put p 0 (+ (p 0) (* ux speed dt)))
      (put p 2 (+ (p 2) (* uz speed dt))))

    # Grid toggle on just-pressed (clears at end of frame after update).
    (when (fbl.input/just-pressed? :toggle-grid)
      (set grid-on (not grid-on)))

    # Fire forward along the last move direction.
    (when (fbl.input/just-pressed? :fire)
      (let [d (get player "dir")]
        (array/push shots @{"pos" @[(p 0) 0.7 (p 2)]
                            "vel" @[(d 0) 0.4 (d 2)]
                            "life" shot-life})))

    # Shots fly with a little gravity; expired ones drop out.
    (var i 0)
    (while (< i (length shots))
      (let [s (shots i)
            pos (get s "pos")
            vel (get s "vel")]
        (put pos 0 (+ (pos 0) (* (vel 0) shot-speed dt)))
        (put pos 1 (+ (pos 1) (* (vel 1) shot-speed dt)))
        (put pos 2 (+ (pos 2) (* (vel 2) shot-speed dt)))
        (put vel 1 (- (vel 1) (* shot-gravity dt)))
        (put s "life" (- (get s "life") dt))
        (if (<= (get s "life") 0)
          (array/remove shots i)
          (++ i))))

    # Script-drawn visuals (docs/protocol.md draw/): queued here, flushed
    # by the harness at present.
    (when grid-on (fbl.draw/grid! 12 1))
    (fbl.draw/plane! [0 0 0] [6 6] [26 188 156])
    (fbl.draw/sphere! p 0.5 [241 196 15])
    (let [d (get player "dir")]
      (fbl.draw/cube-wires! [(+ (p 0) (* 1.2 (d 0))) 0.5 (+ (p 2) (* 1.2 (d 2)))]
                            [0.15 0.5 0.15] [236 240 241]))
    (each s shots
      (fbl.draw/cube! (get s "pos") [0.18 0.18 0.18] [231 76 60]))
    (fbl.draw/text! "input-demo: wasd move | right-click fire | G grid" 12 12 18 [35 45 55])

    # Script-owned HUD: the engine exposes data (fbl.render/stats); the
    # script decides whether, what and where to draw. A pause menu, score
    # or debug readout is just code in a scene's :update.
    (let [s (fbl.render/stats)]
      (fbl.draw/text! (string "FPS " (s :fps)) 12 36 18 [35 45 55]))))

(fbl.scene/register! {:world {:update world-update}})

# Deferred: the scene boots at the end of the first frame.
(fbl.scene/switch! :world)

(print "input-demo scripts ok: janet " janet/version)
