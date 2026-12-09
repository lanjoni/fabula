# shadowmap as a pure Janet script over the shared host
# harness. The platform + cube + robot.glb scene from the raylib example,
# now script-owned: the directional light (with its shadow-caster flag)
# comes from fbl.render/light-add!, arrow keys move it with light-set!
# per frame, and the harness hookup runs the engine shadow pass and
# uploads the fixed-slot shader terms. Arrow-key travel follows the
# original example (3 units/s with +-0.6 clamps before normalization;
# the engine light :dir is the to-light vector).
(import fbl/input :as fbl.input)
(import fbl/scene :as fbl.scene)
(import fbl/render :as fbl.render)
(import fbl/ent :as fbl.ent)
(import fbl/draw :as fbl.draw)
(import fbl/camera :as fbl.camera)

(fbl.input/configure!
  {:key->action {263 :light-left 262 :light-right 265 :light-up 264 :light-down}})

(def assets
  {:robot ["assets/examples/robot.glb" "robot.glb"]})

(defn load-any [paths]
  (var found nil)
  (each p paths
    (when (nil? found)
      (let [f (fiber/new (fn [] (fbl.render/load-gltf p)) :ti)
            res (resume f)]
        (when (= (fiber/status f) :dead) (set found res)))))
  (or found (error (string "load-gltf: not found: " (first paths)))))

# Original example's light control: travel accumulates x/z at 3/s with
# +-0.6 clamps, then normalizes; the engine's to-light dir is -travel.
(def travel @[0.35 -1.0 -0.35])
(def clamp-xy 0.6)
(def key-speed 3.0)

# Auto-orbit at the original's 0.5 rad/s: orbit-rotate! takes pixel
# deltas (dx * 0.007 rad), so the script converts.
(def orbit-rads-per-px 0.007)
(def orbit-speed 0.5)

(var light-id nil)
# The robot's dance animation: fbl.render/anim-frame! takes our own
# running counter and wraps it at the keyframes host-side.
(var robot-h nil)
(var anim-frame 0)

(defn normalize3 [v]
  (let [l (math/sqrt (+ (* (v 0) (v 0)) (* (v 1) (v 1)) (* (v 2) (v 2))))]
    (map (fn [x] (/ x l)) v)))

(fbl.scene/register!
  {:world
   {:create
    (fn []
      # The original's tone: white sun, near-black ambient, gamma on,
      # darker shadow tone (engine default strength is 0.4).
      (fbl.render/set-ambient! [0.1 0.1 0.1])
      (fbl.render/set-gamma! true)
      (let [sun-dir (map (fn [x] (- x)) travel)]
        (set light-id
             (fbl.render/light-add! {:kind :directional
                                     :cast-shadows true
                                     :dir (normalize3 sun-dir)
                                     :color [1 1 1]
                                     :shadow-strength 0.25})))
      (set robot-h (load-any (assets :robot)))
      # Platform spans the original example's 10x1x10 GenMeshCube, cube
      # the 1x1x1 one; robot sits on its y=0.5 origin. The tint colors
      # (BLUE platform, WHITE cube) are the gen-mesh! albedos.
      (fbl.ent/new! :scene {:mesh (fbl.render/gen-mesh! {:kind :cube :size [10 1 10]} [0 (/ 121 255) (/ 241 255)])
                            :pos [0 0 0]})
      (fbl.ent/new! :scene {:mesh (fbl.render/gen-mesh! {:kind :cube :size [1 1 1]}) :pos [1.5 1.0 -1.5]})
      (fbl.ent/new! :scene {:mesh robot-h :pos [0 0.5 0]})
      (fbl.camera/set-mode! :orbit {:center [0 0 0] :distance 17.32
                                    :yaw 0.785 :pitch 0.615}))
    :update
    (fn [i]
      (let [dt (get i :delta)]
        # Arrow keys move the light (original's accumulate-then-normalize).
        (var moved false)
        (when (fbl.input/pressed? :light-left)
          (put travel 0 (min (+ (travel 0) (* key-speed dt)) clamp-xy))
          (set moved true))
        (when (fbl.input/pressed? :light-right)
          (put travel 0 (max (- (travel 0) (* key-speed dt)) (- clamp-xy)))
          (set moved true))
        (when (fbl.input/pressed? :light-up)
          (put travel 2 (min (+ (travel 2) (* key-speed dt)) clamp-xy))
          (set moved true))
        (when (fbl.input/pressed? :light-down)
          (put travel 2 (max (- (travel 2) (* key-speed dt)) (- clamp-xy)))
          (set moved true))
        (when moved
          (fbl.render/light-set! light-id {:dir (normalize3 (map (fn [x] (- x)) travel))}))
        # Auto-orbit: yaw += 0.5 rad/s (original speed).
        (fbl.camera/orbit-rotate! (- (/ (* orbit-speed dt) orbit-rads-per-px)) 0)
        # The robot's dance: per-frame pose advance (wraps at keyframes).
        (set anim-frame (+ anim-frame 1))
        (fbl.render/anim-frame! robot-h 0 anim-frame)
        # Script-owned HUD.
        (let [stats (fbl.render/stats)]
          (fbl.draw/text! "Use the arrow keys to rotate the light!" 10 10 30 [232 46 46])
          (fbl.draw/text! (string "FPS " (stats :fps)) 10 48 18 [232 46 46])
          (fbl.draw/text! "fabula shadowmap (engine shadow pass + fbl.render lights)"
                          10 (- 600 44) 12 [128 128 128]))))}})
(fbl.scene/switch! :world)
