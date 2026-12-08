# Phase 4 item 6: shadow-boxes as a pure Janet script over the shared
# host harness. Dark room of yaw-rotated boxes under a sweeping warm
# spot: the spot comes from fbl.render/light-add! (cast-shadows true;
# light-set! per frame sweeps it), plus a faint non-caster directional
# fill and the near-black set-ambient. The engine hookup rasters the
# spot's depth map with its coverage pattern (straight down at the
# bulb's ground point) and uploads the fixed-slot compare per frame.
#
# Cone angles carry the baseline demo's effective edges: its shader took
# cos(DEGREES) instead of cos(radians), so cos(18 rad)=0.66 and
# cos(21.8 rad)=-0.99 — the cone never cut and the approved look is a
# near-omni pool. The port derives those angles back in degrees.
(import fbl/scene :as fbl.scene)
(import fbl/render :as fbl.render)
(import fbl/ent :as fbl.ent)
(import fbl/draw :as fbl.draw)
(import fbl/camera :as fbl.camera)

(def assets
  {:ground {:color [(/ 236 255) (/ 238 255) (/ 242 255)] :size [30 1 30]}
   :box {:color [(/ 246 255) (/ 232 255) (/ 214 255)] :size [1 1 1]}})

(defn cube-spec [v] [:cube (v 0) (v 1) (v 2)])

# The room: a ground plane and 12 yaw-rotated boxes (same layout as the
# Zig demo). Geometry is two gen-mesh! cubes: one big ground plane and
# a unit box sized/tinted via entity transforms (the committed cube GLB
# stopgaps are gone — the primitive-mesh surface owns boxes now).
(def boxes
  @[[-3 1.5 -2 3 3 3 0.2]
    [2.5 1.0 -3.5 2 2 2 0.5]
    [4.5 2.25 1.5 4.5 4.5 4.5 0.1]
    [-2 0.75 3.0 1.5 1.5 1.5 0.9]
    [0.5 0.5 -5.0 1 1 1 0.3]
    [-5.5 1.0 0.5 2 2 2 0.7]
    [1.0 0.6 4.5 1.2 1.2 1.2 1.2]
    [3.5 0.9 -0.5 1.8 1.8 1.8 0.15]
    [-4.5 2.0 -4.0 4 4 4 0.45]
    [5.5 0.5 4.5 1 1 1 0.6]
    [-1.0 0.4 6.0 0.8 0.8 0.8 0.25]
    [6.0 0.75 -3.0 1.5 1.5 1.5 0.85]])

# Sweep speed, bulb radius/height, and the baseline's effective cone
# (cos(18 rad) = 0.6603 -> 48.66 deg, cos(21.8 rad) = -0.9862 -> 170.66
# deg), plus its falloff and shadow tone.
(def sweep-speed 0.55)
(def bulb-radius 6.5)
(def bulb-y 7.0)
(def range 24.0)
(def inner-deg (/ (* (math/acos 0.6603) 180) math/pi))
(def outer-deg (/ (* (math/acos -0.9862) 180) math/pi))
(def intensity 1.7)
(def shadow-strength 0.1)
(def shadow-bias 0.0009)

(defn yaw-quat [a]
  (def h (/ a 2))
  [0 (math/sin h) 0 (math/cos h)])

(var spot-id nil)
(var sweep 0.0)

(defn bulb-toward [t]
  (def x (* bulb-radius (math/cos t)))
  (def z (* bulb-radius (math/sin t)))
  (def l (math/sqrt (+ (* x x) (* bulb-y bulb-y) (* z z))))
  # dir = bulb -> center, like the demo's setSpot.
  [(- (/ x l)) (- (/ bulb-y l)) (- (/ z l))])

(defn bulb-pos [t]
  [(* bulb-radius (math/cos t)) bulb-y (* bulb-radius (math/sin t))])

(fbl.scene/register!
  {:world
   {:create
    (fn []
      # Baseline tone: near-black ambient, faint cool directional fill
      # (no shadow: the one caster slot owns the spot).
      (fbl.render/set-ambient! [0.045 0.05 0.06])
      (fbl.render/light-add! {:kind :directional
                              :dir [0.25 1 0.35]
                              :color [0.05 0.055 0.06]})
      (set spot-id
           (fbl.render/light-add! {:kind :spot
                                   :cast-shadows true
                                   :pos (bulb-pos 0)
                                   :dir (bulb-toward 0)
                                   :color [1 0.9 0.75]
                                   :intensity intensity
                                   :range range
                                   :inner-deg inner-deg
                                   :outer-deg outer-deg
                                   :shadow-bias shadow-bias
                                   :shadow-strength shadow-strength}))
      # Ground at y=0 (30x1x30 gen-mesh! cube sunk half a unit) and the
      # yaw box instances: one shared unit box, geometry via entity
      # transforms.
      (fbl.ent/new! :room {:mesh (fbl.render/gen-mesh! (cube-spec (get-in assets [:ground :size]))
                                                      (get-in assets [:ground :color]))
                           :pos [0 -0.5 0]})
      (def box-mesh (fbl.render/gen-mesh! (cube-spec (get-in assets [:box :size]))
                                          (get-in assets [:box :color])))
      (each b boxes
        (fbl.ent/new! :room {:mesh box-mesh
                             :pos [(b 0) (b 1) (b 2)]
                             :rot (yaw-quat (b 6))
                             :scale [(b 3) (b 4) (b 5)]}))
      (fbl.camera/set-mode! :orbit {:center [0 2 0] :distance 46.2
                                    :pitch 1.29 :yaw 0.7}))
    :update
    (fn [arg]
      (def t (+ sweep (* sweep-speed (arg :delta))))
      (set sweep t)
      (def sp (bulb-pos t))
      (fbl.render/light-set! spot-id {:pos sp :dir (bulb-toward t)})
      # Bulb marker: wire ball at the bulb, aim line to the center.
      (fbl.draw/sphere-wires! sp 0.25 [240 40 220])
      (fbl.draw/line! sp [0 0 0] [240 40 220])
      (def stats (fbl.render/stats))
      (fbl.draw/text! "fabula shadow-boxes: dark room + moving spotlight + shadows"
                      10 10 18 [135 206 235])
      (fbl.draw/text! (string "FPS " (stats :fps)) 10 34 18 [135 206 235]))}})
(fbl.scene/switch! :world)
