# Jolt Hello World port (pyramid from the perf
# test's PyramidScene) on fbl.phys — pure Janet over the host harness.
# Physics is stepped by the engine (fixed 1/60, catch-up capped); the
# script only reads poses and sets velocities. Visuals are script-drawn
# via fbl.draw; the engine auto-draws nothing here (no :mesh entities).
#
# Controls: WASD walk (camera-relative via fbl.camera/pos,target),
# Space jump, left-click launches a ball along the camera's forward.
# Right-hold orbits, wheel zooms (harness feed).
#
# Notes:
# - fbl.draw has no rotation knob: ramps draw as a solid staircase whose
#   silhouette matches the tilted box (the physics shape is exact).
# - Camera: the script uses only fbl.camera/pos + target (already
#   protocol); the follow/picking mode surface is not exercised.

(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/scene :as fbl.scene)
(import fbl/ent :as fbl.ent)
(import fbl/phys :as fbl.phys)
(import fbl/draw :as fbl.draw)
(import fbl/render :as fbl.render)

(fbl.input/configure!
  {:key->action {fbl.keys/w :fwd fbl.keys/s :back fbl.keys/a :left fbl.keys/d :right fbl.keys/space :jump}
   :button->action {fbl.keys/mouse-left :fire}
   :axis-index->action {5 :fire}})

(def walk-speed 4)
(def jump-speed 6.5)
(def ball-speed 45)
(def ball-radius 0.4)
(var ball-cap 40)

# Jolt default density is 1000 kg/m^3; gameplay-scale props set :mass.
(def crate-mass 4)

# PyramidScene layout, 1 m boxes.
(var pyramid-height 6)
(var box-half 0.5)

# Colors [r g b].
(def col-floor [35 120 60])
(def col-box [230 126 34])
(def col-box-wire [146 43 33])
(def col-sphere [52 101 235])
(def col-capsule [155 89 182])
(def col-cylinder [241 196 15])
(def col-wall [130 130 130])
(def col-ramp [146 92 43])
(def col-char [46 204 113])
(def col-ball [214 68 178])
(def col-hud [35 45 55])

# State bags (module singletons): ids of spawned things, per kind.
(var player-id nil)
(var facing @[-1 0 0])
(var pyramid @[])
(var drops @{})
(var walls @[])
(var ramps @[])
(var balls @[])

(defn spawn-pyramid []
  (var i 0)
  (while (< i pyramid-height)
    (let [lo (div i 2)
          hi (- pyramid-height (div (+ i 1) 2))
          shift (if (= 1 (band i 1)) box-half 0)]
      (var j lo)
      (while (< j hi)
        (var k lo)
        (while (< k hi)
          (let [x (+ (- pyramid-height) (* 1.0 j) shift)
                y (+ box-half (* 1.1 i))
                z (+ (- pyramid-height) (* 1.0 k) shift)]
            (array/push pyramid
                        (fbl.phys/body-add! {:origin :pyramid
                                             :shape {:kind :box :size [box-half box-half box-half]}
                                             :pos [x y z]
                                             :friction 0.6
                                             :restitution 0.05
                                             :mass crate-mass})))
          (++ k))
        (++ j)))
    (++ i)))

(defn spawn-statics []
  # HelloWorld floor: a large static box, top face at y = 0.
  (fbl.phys/body-add! {:origin :level :shape {:kind :box :size [30 1 30]} :pos [0 -1 0]
                       :motion :static :restitution 0})
  # North fence wall.
  (array/push walls {:id (fbl.phys/body-add! {:origin :level :shape {:kind :box :size [3 1 0.3]}
                                              :pos [5.6 1.0 10] :motion :static})
                     :he [3 1 0.3]})
  # Ramps east of the spawn, rising eastward: rotated static boxes.
  (defn ramp [he pos deg]
    (let [h (* deg 0.5 (/ math/pi 180))
          rot [0 0 (math/sin h) (math/cos h)]]
      (array/push ramps {:id (fbl.phys/body-add! {:origin :level :shape {:kind :box :size [(he 0) (he 1) (he 2)]}
                                                  :pos pos :rot rot :motion :static})
                         :he he :deg deg})))
  (ramp [3 0.25 2.5] [10.5 0.80 -3.4] 20)  # walkable (max_slope 50)
  (ramp [2 0.25 2.5] [15.2 1.75 0.3] 60))  # refused: too steep

(defn spawn-drops []
  (let [sphere-id (fbl.phys/body-add! {:origin :level :shape {:kind :sphere :size [0.5]}
                                       :pos [-4 2 0] :mass 8 :restitution 0.5})]
    (fbl.phys/set-velocity! sphere-id [0 -5 0])
    (put drops :sphere sphere-id)
    (put drops :capsule (fbl.phys/body-add! {:origin :level :shape {:kind :capsule :size [0.4 0.3]}
                                             :pos [3 3 2] :mass 8 :restitution 0.3
                                             :angular-damping 1}))
    (put drops :cylinder (fbl.phys/body-add! {:origin :level :shape {:kind :cylinder :size [0.5 0.35]}
                                              :pos [-3 4 2] :mass 8 :restitution 0.3
                                              :angular-damping 1}))))

(defn spawn-player []
  # Light (20 kg) so standing on the 4 kg crates keeps the pyramid calm;
  # strong enough to shove the loaded base boxes.
  (set player-id
       (fbl.phys/character-new! {:origin :player :pos [5 0.8 -1.2]
                                 :half-height 0.5 :radius 0.3
                                 :max-slope-deg 50 :mass 20 :max-strength 300})))

(defn launch-ball [from]
  (let [id (fbl.phys/body-add! {:origin :balls :shape {:kind :sphere :size [ball-radius]}
                                :pos from :mass 4 :restitution 0.6})]
    (fbl.phys/set-velocity! id (tuple (* ball-speed (facing 0)) 0 (* ball-speed (facing 2))))
    (array/push balls id)
    # Keep the body count bounded when the click-happy test drives it.
    # array/remove returns the array, not the removed element.
    (when (> (length balls) ball-cap)
      (let [old (in balls 0)]
        (array/remove balls 0)
        (fbl.phys/body-remove! old)))))

(defn draw-hud [bodies]
  (fbl.draw/text!
    "physics-shapes: WASD walk, Space jump, click launches balls | pyramid west, ramps east"
    12 12 17 col-hud)
  (let [s (fbl.render/stats)]
    (fbl.draw/text! (string "FPS " (s :fps) "  bodies " bodies) 12 36 17 col-hud)))

# Camera-relative movement basis, from the harness-published camera
# pose: [forward-x forward-z right-x right-z] on the xz plane. Falls
# back to forward -z when the camera sits on its look target.
(defn camera-basis []
  (let [cam-pos (fbl.camera/pos)
        cam-target (fbl.camera/target)
        to-target-x (- (cam-target 0) (cam-pos 0))
        to-target-z (- (cam-target 2) (cam-pos 2))
        planar-len
        (math/sqrt (+ (* to-target-x to-target-x)
                      (* to-target-z to-target-z)))]
    (if (> planar-len 0.0001)
      (let [forward-x (/ to-target-x planar-len)
            forward-z (/ to-target-z planar-len)]
        # Right is forward rotated -90 deg on the horizontal plane.
        [forward-x forward-z (- forward-z) forward-x])
      [0 -1 1 0])))

(defn move-player []
  # WASD camera-relative: the script derives the xz camera basis from
  # fbl.camera/pos + target (published by the harness each frame).
  (let [[forward-x forward-z right-x right-z] (camera-basis)
        fwd (+ (if (fbl.input/pressed? :fwd) 1 0) (if (fbl.input/pressed? :back) -1 0))
        strafe (+ (if (fbl.input/pressed? :right) 1 0) (if (fbl.input/pressed? :left) -1 0))
        dx (+ (* forward-x fwd) (* right-x strafe))
        dz (+ (* forward-z fwd) (* right-z strafe))
        len (math/sqrt (+ (* dx dx) (* dz dz)))]
    (put facing 0 forward-x)
    (put facing 2 forward-z)
    (var mv [0 0])
    (when (> len 0.0001)
      (set mv [(/ dx len) (/ dz len)]))
    (var vy (get (fbl.phys/character-velocity player-id) 1))
    (if (and (fbl.input/just-pressed? :jump) (fbl.phys/character-on-ground? player-id))
      (set vy jump-speed)
      (when (fbl.phys/character-on-ground? player-id) (set vy 0)))
    (fbl.phys/character-set-velocity! player-id
                                      [(* walk-speed (mv 0)) vy (* walk-speed (mv 1))])
    (when (fbl.input/just-pressed? :fire)
      (let [p (fbl.ent/get-pos player-id)]
        (launch-ball [(p 0) (+ (p 1) 0.6) (p 2)])))))

# One tilted ramp as a solid staircase whose silhouette follows the
# box's top face (fbl.draw has no rotation knob): steps rise from the
# ground to the incline, so the ramp reads as geometry, not floating
# wires. Physics stays the exact tilted box; walk feel matches the
# stairs.
(defn draw-ramp [r]
  (let [p (fbl.ent/get-pos (r :id))
        he (r :he)
        ang (* (r :deg) (/ math/pi 180))
        n 12]
    (var s 0)
    (while (< s n)
      (let [local-x (* (he 0) (- (* 2 (/ (+ s 0.5) n)) 1))
            top (+ (+ (p 1) (* local-x (math/sin ang))) (he 1))
            step-h (max top 0.02)]
        (fbl.draw/cube!
          [(+ (p 0) (* local-x (math/cos ang))) (/ step-h 2) (p 2)]
          [(+ (* (he 0) 2 (math/cos ang) (/ 0.5 n)) 0.01) (/ step-h 2) (he 2)]
          col-ramp))
      (++ s))))

(defn draw-arena []
  (fbl.draw/grid! 30 1)
  (fbl.draw/cube! [0 -1 0] [30 1 30] col-floor)
  (each b walls
    (fbl.draw/cube! (fbl.ent/get-pos (b :id)) (b :he) col-wall))
  (each r ramps (draw-ramp r)))

(defn draw-bodies []
  # Poses come from fbl.ent (synced every frame); fbl.draw queues
  # primitives from :update freely.
  (each id pyramid
    (let [p (fbl.ent/get-pos id)]
      (fbl.draw/cube! p [box-half box-half box-half] col-box)
      (fbl.draw/cube-wires! p [box-half box-half box-half] col-box-wire)))
  (when-let [sid (drops :sphere)]
    (fbl.draw/sphere! (fbl.ent/get-pos sid) 0.5 col-sphere))
  (when-let [cid (drops :capsule)]
    (fbl.draw/capsule! (fbl.ent/get-pos cid) 0.4 0.3 col-capsule))
  (when-let [cid (drops :cylinder)]
    (fbl.draw/cylinder! (fbl.ent/get-pos cid) 0.5 0.35 col-cylinder))
  (each id balls
    (fbl.draw/sphere! (fbl.ent/get-pos id) ball-radius col-ball))
  (fbl.draw/capsule! (fbl.ent/get-pos player-id) 0.5 0.3 col-char))

(defn world-update [arg]
  (move-player)
  (draw-arena)
  (draw-bodies)
  (draw-hud (+ (length pyramid) (length balls) 8)))

(fbl.scene/register! {:world {:create (fn []
                                       (spawn-statics)
                                       (spawn-pyramid)
                                       (spawn-drops)
                                       (spawn-player))
                              :update world-update}})

(fbl.scene/switch! :world)

(print "physics-shapes scripts ok: janet " janet/version)
