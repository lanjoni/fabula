(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/render :as fbl.render)
(import fbl/scene :as fbl.scene)

(def robot-path "assets/examples/robot.glb")
(def morph-path "assets/examples/morph.glb")

# robot.glb clip indices
(def- clip-dance 0)
(def- clip-idle 2)
(def- clip-punch 5)
(def- clip-walk 10)

(var walker nil)
(var dancer nil)
(var hero nil)
(var blob nil)
(var hero-speed 1)
(var elapsed 0)
(var walker-steps 0)
(var punch-hits 0)
(var last-event :none)
(var morph-weights [0 0])

(fbl.input/configure!
  {:key->action {fbl.keys/one :clip-walk
                 fbl.keys/two :clip-idle
                 fbl.keys/three :clip-dance
                 fbl.keys/space :punch
                 fbl.keys/zero :stop
                 fbl.keys/minus :slow
                 fbl.keys/equal :fast}})

(defn- drain-events! [entity on-event]
  (each ev (fbl.ent/anim-events entity)
    (set last-event ev)
    (on-event ev)))

(defn- hero-return-idle! []
  (when (= clip-punch (fbl.ent/anim-clip hero))
    (fbl.ent/anim-play! hero clip-idle {:loop true :fade 0.25})))

(defn- handle-input! []
  (when (fbl.input/just-pressed? :clip-walk)
    (fbl.ent/anim-play! hero clip-walk {:loop true :fade 0.35}))
  (when (fbl.input/just-pressed? :clip-idle)
    (fbl.ent/anim-play! hero clip-idle {:loop true :fade 0.35}))
  (when (fbl.input/just-pressed? :clip-dance)
    (fbl.ent/anim-play! hero clip-dance {:loop true :fade 0.35}))
  (when (fbl.input/just-pressed? :punch)
    (fbl.ent/anim-play! hero clip-punch {:fade 0.12}))
  (when (fbl.input/just-pressed? :stop)
    (fbl.ent/anim-stop! hero))
  (when (fbl.input/just-pressed? :slow)
    (set hero-speed (max 0.25 (- hero-speed 0.25)))
    (fbl.ent/anim-speed! hero hero-speed))
  (when (fbl.input/just-pressed? :fast)
    (set hero-speed (min 2.5 (+ hero-speed 0.25)))
    (fbl.ent/anim-speed! hero hero-speed)))

(defn- create! []
  (set elapsed 0)
  (set hero-speed 1)
  (set walker-steps 0)
  (set punch-hits 0)
  (set last-event :none)
  (set morph-weights [0 0])
  (fbl.render/light-add! {:kind :directional
                          :dir [0.4 0.85 0.55]
                          :color [0.95 0.92 0.86]
                          :intensity 1.0})
  (fbl.render/light-add! {:kind :point
                          :pos [4 4 3]
                          :color [0.4 0.55 0.8]
                          :intensity 1.2
                          :range 16})
  (fbl.ent/new! :anim-demo {:mesh (fbl.render/gen-mesh! {:kind :cube :size [20 0.4 10]} [0.16 0.2 0.26])
                            :pos [0 -0.2 0]})

  (let [robot (fbl.render/load-gltf robot-path)
        morph (fbl.render/load-gltf morph-path)]
    # Clip markers: walk footsteps and punch hit/recover events.
    (fbl.render/anim-events! robot clip-walk [{:time 0.28 :name :step}
                                              {:time 0.72 :name :step}])
    (fbl.render/anim-events! robot clip-punch [{:time 0.28 :name :hit}
                                               {:time 0.70 :name :recover}])

    # Three robots share one mesh handle with independent playback.
    (set walker (fbl.ent/new! :anim-demo {:mesh robot :pos [-3.6 0 0] :scale [0.55 0.55 0.55]}))
    (fbl.ent/anim-play! walker clip-walk {:loop true :speed 1})

    (set dancer (fbl.ent/new! :anim-demo {:mesh robot :pos [-1.2 0 0] :scale [0.55 0.55 0.55]}))
    (fbl.ent/anim-play! dancer clip-dance {:loop true :speed 0.8})

    (set hero (fbl.ent/new! :anim-demo {:mesh robot :pos [1.2 0 0] :scale [0.55 0.55 0.55]}))
    (fbl.ent/anim-play! hero clip-idle {:loop true :speed 1})

    # Morph-target blob driven by fbl.ent/anim-weights!.
    (set blob (fbl.ent/new! :anim-demo {:mesh morph :pos [3.9 1.05 0] :scale [0.95 0.95 0.95]})))

  (fbl.camera/set-mode! :orbit {:center [0 1.0 0] :distance 11.5 :yaw 0.0 :pitch 0.24}))

(defn- update! [frame]
  (let [dt (frame :delta)
        t (+ elapsed dt)]
    (set elapsed t)
    (handle-input!)
    (drain-events! walker (fn [ev] (when (= ev :step) (++ walker-steps))))
    (drain-events! hero
                   (fn [ev]
                     (when (= ev :hit) (++ punch-hits))
                     (when (= ev :recover) (hero-return-idle!))))

    # Morph weights oscillate between the two glTF targets.
    (let [w0 (* 0.5 (+ 1 (math/sin (* t 2.1))))
          w1 (* 0.5 (+ 1 (math/sin (+ (* t 1.3) 0.9))))]
      (set morph-weights [w0 w1])
      (fbl.ent/anim-weights! blob [w0 w1]))

    (fbl.draw/text! "Fabula animation demo" 20 18 28 [236 242 248])
    (fbl.draw/text! "1 walk   2 idle   3 dance   Space punch   0 stop   -/= speed"
                    20 54 17 [176 196 212])
    (let [hero-clip (fbl.ent/anim-clip hero)
          hero-time (or (fbl.ent/anim-time hero) 0)
          clip-name (case hero-clip
                      0 "dance"
                      1 "death"
                      2 "idle"
                      5 "punch"
                      10 "walk"
                      (if (nil? hero-clip) "stopped" (string "clip " hero-clip)))]
      (fbl.draw/text!
        (string "hero: " clip-name
                "  t=" (* 0.01 (math/floor (* hero-time 100)))
                "  speed=" hero-speed
                "  hits=" punch-hits)
        20 86 16 [150 210 235])
      (fbl.draw/text!
        (string "walker steps=" walker-steps
                "   last event=" last-event
                "   morph=[" (* 0.01 (math/floor (* (morph-weights 0) 100)))
                " " (* 0.01 (math/floor (* (morph-weights 1) 100))) "]")
        20 112 16 [150 210 235]))))

(defn- destroy! []
  (fbl.ent/remove-by-origin! :anim-demo)
  (set walker nil)
  (set dancer nil)
  (set hero nil)
  (set blob nil))

(fbl.scene/register! {:world {:create create! :update update! :destroy destroy!}})
(fbl.scene/switch! :world)
