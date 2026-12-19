(import fbl/camera :as fbl.camera)
(import fbl/draw :as fbl.draw)
(import fbl/ent :as fbl.ent)
(import fbl/game :as fbl.game)
(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/nav :as fbl.nav)
(import fbl/phys :as fbl.phys)
(import fbl/render :as fbl.render)
(import fbl/scene :as fbl.scene)

(def robot-path "assets/examples/robot.glb")
(def floor-half 8)
(def wall-pos [0 1.2 0])
(def wall-he [0.4 1.2 2.5])
(def agent-speed 2.6)
(def agent-radius 0.35)
(def agent-a [-4 0 3])
(def agent-b [4 0 -3])
(def ball-pos [4 3 1])
(def robot-pos [-2.8 0 -4.5])

(def col-floor [30 66 52])
(def col-wall [104 116 138])
(def col-ball [255 196 120])
(def col-agent [130 220 255])
(def col-path [255 221 111])
(def col-hud [232 241 247])

(fbl.input/configure!
  {:key->action {fbl.keys/space :pause
                 fbl.keys/one :scale-1
                 fbl.keys/two :scale-half
                 fbl.keys/three :scale-quarter
                 fbl.keys/four :scale-2}})

(defn soup-plane [verts tris pos he]
  (let [base (/ (length verts) 3)
        x0 (- (pos 0) (he 0))
        x1 (+ (pos 0) (he 0))
        z0 (- (pos 2) (he 1))
        z1 (+ (pos 2) (he 1))]
    (array/push verts x0 (pos 1) z1 x1 (pos 1) z1 x1 (pos 1) z0 x0 (pos 1) z0)
    (array/push tris base (+ base 1) (+ base 2) base (+ base 2) (+ base 3))))

(defn soup-box [verts tris pos he]
  (let [base (/ (length verts) 3)
        idx (fn [n] (+ base n))
        corners @[]]
    (each [sx sy sz] [[-1 -1 -1] [1 -1 -1] [1 -1 1] [-1 -1 1]
                      [-1 1 -1] [1 1 -1] [1 1 1] [-1 1 1]]
      (array/push corners [(+ (pos 0) (* sx (he 0)))
                           (+ (pos 1) (* sy (he 1)))
                           (+ (pos 2) (* sz (he 2)))]))
    (each c corners (array/push verts (c 0) (c 1) (c 2)))
    (array/push tris
              (idx 4) (idx 5) (idx 6)
              (idx 4) (idx 6) (idx 7)
              (idx 0) (idx 1) (idx 5)
              (idx 0) (idx 5) (idx 4)
              (idx 2) (idx 3) (idx 7)
              (idx 2) (idx 7) (idx 6)
              (idx 3) (idx 0) (idx 4)
              (idx 3) (idx 4) (idx 7)
              (idx 1) (idx 2) (idx 6)
              (idx 1) (idx 6) (idx 5))))

(var ball nil)
(var robot nil)
(var agent @{:pos (array ;agent-a) :goal agent-b :path @[] :wp 0})
(var sim-time 0)
(var play-scale 1)
(var scale-label 1)

(defn bake-level []
  (let [verts @[]
        tris @[]]
    (soup-plane verts tris [0 0 0] [floor-half floor-half])
    (soup-box verts tris wall-pos wall-he)
    (fbl.nav/bake! [{:verts verts :tris tris}] {:radius agent-radius})))

(defn send-agent [a]
  (let [path (fbl.nav/find-path (a :pos) (a :goal))]
    (put a :path (if path (array/slice path 1) @[]))
    (put a :wp 0)))

(defn update-agent [dt]
  (let [a agent
        path (a :path)]
    (if (empty? path)
      (do
        (put a :goal (if (= ((a :goal) 0) 4) agent-a agent-b))
        (send-agent a))
      (let [wp (path (a :wp))
            pos (a :pos)
            dx (- (wp 0) (pos 0))
            dz (- (wp 2) (pos 2))
            dist (math/sqrt (+ (* dx dx) (* dz dz)))]
        (if (< dist 0.15)
          (do
            (put a :wp (+ 1 (a :wp)))
            (when (>= (a :wp) (length path))
              (put a :path @[])
              (put a :goal (if (= ((a :goal) 0) 4) agent-a agent-b))
              (send-agent a)))
          (let [move (min (* agent-speed dt) dist)]
            (put pos 0 (+ (pos 0) (* (/ dx dist) move)))
            (put pos 2 (+ (pos 2) (* (/ dz dist) move)))))))))

(defn draw-agent []
  (let [pos (agent :pos)
        goal (agent :goal)
        path (agent :path)]
    (fbl.draw/line! [(pos 0) 0.08 (pos 2)]
                    [(goal 0) 0.08 (goal 2)] col-path)
    (each p path
      (fbl.draw/cube-wires! [(p 0) 0.2 (p 2)] [0.08 0.08 0.08] col-path))
    (fbl.draw/cylinder! [(pos 0) 0.55 (pos 2)] 0.55 agent-radius col-agent)
    (fbl.draw/sphere! [(pos 0) 1.35 (pos 2)] 0.28 col-agent)))

(defn scale-name [scale]
  (cond
    (= scale 0) "PAUSED"
    (= scale 1) "1x"
    (= scale 2) "2x"
    (= scale 0.5) "0.5x"
    (= scale 0.25) "0.25x"
    (string scale "x")))

(defn create! []
  (set sim-time 0)
  (set play-scale 1)
  (fbl.game/set-time-scale! 1)
  (bake-level)
  (set agent @{:pos (array ;agent-a) :goal agent-b :path @[] :wp 0})
  (send-agent agent)
  (fbl.phys/body-add! {:origin :scene
                       :shape {:kind :box :size [floor-half 0.5 floor-half]}
                       :pos [0 -0.5 0]
                       :motion :static})
  (fbl.phys/body-add! {:origin :scene
                       :shape {:kind :box :size wall-he}
                       :pos wall-pos
                       :motion :static})
  (set ball (fbl.phys/body-add! {:origin :scene
                                 :shape {:kind :sphere :size [0.45]}
                                 :pos ball-pos
                                 :restitution 0.8
                                 :friction 0.05}))
  (set robot (fbl.render/load-gltf robot-path))
  (fbl.ent/new! :scene {:mesh robot :pos robot-pos :scale [0.8 0.8 0.8]})
  (when (> (fbl.render/anim-count robot) 0)
    (fbl.render/anim-play! robot 0 true))
  (fbl.camera/set-mode! :orbit {:center [0 1 0] :distance 15 :yaw 0.75 :pitch 0.5}))

(defn handle-scale! []
  (when (fbl.input/just-pressed? :scale-1)
    (set play-scale 1) (set scale-label 1)
    (fbl.game/set-time-scale! 1))
  (when (fbl.input/just-pressed? :scale-half)
    (set play-scale 0.5) (set scale-label 0.5)
    (fbl.game/set-time-scale! 0.5))
  (when (fbl.input/just-pressed? :scale-quarter)
    (set play-scale 0.25) (set scale-label 0.25)
    (fbl.game/set-time-scale! 0.25))
  (when (fbl.input/just-pressed? :scale-2)
    (set play-scale 2) (set scale-label 2)
    (fbl.game/set-time-scale! 2))
  (when (fbl.input/just-pressed? :pause)
    (if (= 0 (fbl.game/time-scale))
      (fbl.game/set-time-scale! play-scale)
      (fbl.game/set-time-scale! 0))))

(defn update! [frame]
  (handle-scale!)
  (let [dt (frame :delta)
        scale (fbl.game/time-scale)]
    (set sim-time (+ sim-time dt))
    (update-agent dt)
    (when (> dt 0)
      (let [pos (fbl.phys/body-pos ball)]
        (when (< (pos 1) 0.85)
          (fbl.phys/set-velocity! ball [0 7 0]))))
    (fbl.draw/grid! 16 1)
    (fbl.draw/plane! [0 0 0] [floor-half floor-half] col-floor)
    (fbl.draw/cube! wall-pos wall-he col-wall)
    (fbl.draw/cube-wires! wall-pos wall-he [160 176 200])
    (draw-agent)
    (fbl.draw/sphere! [0 0 0] 0.45 col-ball ball)
    (let [bpos (fbl.phys/body-pos ball)]
      (fbl.draw/sphere-wires! bpos 0.55 [255 230 190]))
    (fbl.draw/text! "fabula time-demo: one time scale drives scripts, Jolt, Recast agents, and raylib animation"
                    16 14 18 col-hud)
    (fbl.draw/text! (string "scale " (scale-name scale)
                            "   sim time " (/ (math/floor (* sim-time 100)) 100)
                            "   frame " (fbl.game/frame))
                    16 42 18 col-hud)
    (fbl.draw/text! "1: 1x   2: 0.5x   3: 0.25x   4: 2x   Space: pause/resume"
                    16 68 18 [170 196 214])))

(defn destroy! []
  (fbl.nav/bake! nil {})
  (fbl.ent/remove-by-origin! :scene)
  (fbl.game/set-time-scale! 1)
  (set ball nil)
  (set robot nil)
  (set agent @{:pos (array ;agent-a) :goal agent-b :path @[] :wp 0}))

(fbl.scene/register! {:world {:create create! :update update! :destroy destroy!}})
(fbl.scene/switch! :world)
