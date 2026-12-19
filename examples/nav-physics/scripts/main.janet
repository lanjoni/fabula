# nav-physics over fbl.nav + fbl.phys + fbl.camera —
# pure Janet. Static geometry (floor, doorway walls, pillars) exists
# THREE ways: one triangle soup for the navmesh bake, static Jolt bodies
# for collision, and fbl.draw primitives for visibility. Dynamic crates
# are bodies but never enter the bake: paths plan through crate
# positions, and agents shove them via a chest-height probe raycast +
# velocity-set (idempotent; impulses at 60 Hz accumulate explosively).
#
# Agents wander to fbl.nav/random-point goals along find-path corners.
# Left-click sends the agents to the picked floor point (screen-ray ->
# y=0 plane intersection; the navmesh rejects off-mesh goals). The
# camera is fbl.camera :orbit whose center is damped toward the agents'
# centroid (:update knob, until a follow-entity exists).
#
# Notes:
# - no mesh-overlay draw path in fbl.draw: the navmesh debug surface
#   (N toggle of the Zig demo) stays host debug, not ported.
# - FABULA_PROBE pins agent 0 to the scripted lane via navphysics/probe.

(import fbl/input :as fbl.input)
(import fbl/keys :as fbl.keys)
(import fbl/scene :as fbl.scene)
(import fbl/ent :as fbl.ent)
(import fbl/phys :as fbl.phys)
(import fbl/nav :as fbl.nav)
(import fbl/draw :as fbl.draw)
(import fbl/camera :as fbl.camera)
(import fbl/render :as fbl.render)
(import fbl/game :as fbl.game)

(fbl.input/configure!
  {:key->action {}
   :button->action {fbl.keys/mouse-left :send}
   :axis-index->action {6 :send}})  # left trigger: gamepads send agents too

(var probe false)
(var dbg false)

(def floor-half 20)
(def obstacles [[0 1.2 -8 0.4 1.2 6.5]
                [0 1.2 8 0.4 1.2 6.5]
                [-10 1 -10 1 1 1]
                [-10 1 5 1 1 1]
                [10 1 -5 1 1 1]])

(def crate-h 0.4)
(def crate-pos [[-6 0.4 0]   # the FABULA_PROBE lane (agent 0 walks it)
                [-3 0.4 0.9]
                [2 0.4 -2.5]
                [4.5 0.4 1.5]
                [-1.5 0.4 4]
                [7 0.4 -6]])

(def crate-mass 4)
(def agent-count 5)
(def agent-radius 0.3)
(def agent-half 0.5)
(def agent-speeds [2.0 2.6 1.6 2.2 1.8])
(def agent-colors [[203 67 53] [241 196 15] [155 89 182] [214 68 178] [93 173 226]])

# Push probe: chest height ahead along walk dir; crate reach + radius.
(def push-len 0.75)
(def push-speed 1.6)

(def probe-spawn [-3 0.9 0])
(def probe-goal [-9 0.1 0])

# Colors [r g b].
(def col-floor [35 120 60])
(def col-obstacle [130 130 130])
(def col-obstacle-wire [70 70 70])
(def col-crate [230 126 34])
(def col-crate-wire [146 43 33])
(def col-hud [35 45 55])
(def col-click [240 240 240])

# State bags (module singletons).
(var crate-ids @[])
(var crate-set @{})
(var agents @[])
(var click-marker nil)
(var cam-center @[0 0 0])

# --- triangle soup (winding must face up; mirrors nav.zig helpers) ---

(defn soup-plane [s cx cy cz hx hz]
  (let [b (div (length (s :verts)) 3)
        x0 (- cx hx)
        x1 (+ cx hx)
        z0 (- cz hz)
        z1 (+ cz hz)]
    (each v [x0 cy z1  x1 cy z1  x1 cy z0  x0 cy z0]
      (array/push (s :verts) v))
    (each t [b (+ b 1) (+ b 2)  b (+ b 2) (+ b 3)]
      (array/push (s :tris) t))))

(defn soup-box [s px py pz hx hy hz]
  (let [b (div (length (s :verts)) 3)]
    (each c [[(- px hx) (- py hy) (- pz hz)]
             [(+ px hx) (- py hy) (- pz hz)]
             [(+ px hx) (- py hy) (+ pz hz)]
             [(- px hx) (- py hy) (+ pz hz)]
             [(- px hx) (+ py hy) (- pz hz)]
             [(+ px hx) (+ py hy) (- pz hz)]
             [(+ px hx) (+ py hy) (+ pz hz)]
             [(- px hx) (+ py hy) (+ pz hz)]]
      (each v c (array/push (s :verts) v)))
    (each t [0 3 2  0 2 1     # bottom (-Y)
             4 5 6  4 6 7     # top (+Y)
             0 1 5  0 5 4     # -Z
             2 3 7  2 7 6     # +Z
             3 0 4  3 4 7     # -X
             1 2 6  1 6 5]    # +X
      (array/push (s :tris) (+ b t)))))

# --- paths and wandering ---

(defn set-path [a goal]
  (let [path (fbl.nav/find-path
              (fbl.ent/get-pos (a :id)) goal)]
    (if (and path (> (length path) 1))
      (do (put a :path path)
          (put a :goal goal)
          (put a :wp 1)
          (when dbg
            (navphysics/log
              (string/format "f%d set-path a%d OK len %d goal %.1f,%.1f"
                             (fbl.game/frame) (a :idx) (length path)
                             (goal 0) (goal 2))))
          true)
      # Unreachable: no marker (a stale goal would flicker the ball and
      # stall the agent until the next wander tick).
      (do (when dbg
            (navphysics/log
              (string/format "f%d set-path a%d FAIL goal %.1f,%.1f path %s"
                             (fbl.game/frame) (a :idx) (goal 0) (goal 2)
                             (if path (string "len " (length path)) "nil"))))
          (put a :path @[])
          (put a :goal nil)
          (put a :wp 0)
          false))))

(defn wander [a]
  (var tries 8)
  (var routed false)
  (while (and (> tries 0) (not routed))
    (when-let [pt (fbl.nav/random-point)]
      (set routed (set-path a pt)))
    (-- tries))
  (when (and dbg (not routed))
    (navphysics/log
      (string/format "f%d wander a%d EXHAUSTED" (fbl.game/frame) (a :idx)))))

(defn push-probe [a pos nx nz]
  (let [chest [(pos 0) (- (pos 1) agent-half) (pos 2)]
        ahead [(+ (pos 0) (* nx push-len)) (chest 1) (+ (pos 2) (* nz push-len))]]
    (when-let [hit (fbl.phys/raycast chest ahead)]
      (when-let [body (hit :body)]
        (when (get crate-set body)
          (fbl.phys/set-velocity! body
                                  [(* nx push-speed) 0.4 (* nz push-speed)]))))))

(defn step-agent [a]
  (let [id (a :id)
        pos (fbl.ent/get-pos id)
        path (a :path)
        n (length path)]
    (var wp (a :wp))
    (var vx 0)
    (var vz 0)
    (if (>= wp n)
      (when (fbl.phys/character-on-ground? id)
        (when (and dbg (> n 0))
          (navphysics/log
            (string/format "f%d a%d DONE pos %.1f,%.1f len %d wp %d %s"
                           (fbl.game/frame) (a :idx) (pos 0) (pos 2) n wp
                           (if (a :goal) (string/format "goal %.1f,%.1f" ((a :goal) 0) ((a :goal) 2)) "(goal nil)"))))
        (if (a :probe)
          (set-path a probe-goal)  # the lane re-pins: the gate stats stay readable
          (wander a)))
      (let [target (path wp)
            dx (- (target 0) (pos 0))
            dz (- (target 2) (pos 2))
            dist (math/sqrt (+ (* dx dx) (* dz dz)))]
        (if (< dist 0.4)
          (do (++ wp) (put a :wp wp))
          (let [nx (/ dx dist)
                nz (/ dz dist)]
            (set vx (* (a :speed) nx))
            (set vz (* (a :speed) nz))
            (push-probe a pos nx nz)))))
    (let [vy (get (fbl.phys/character-velocity id) 1)]
      (fbl.phys/character-set-velocity! id [vx vy vz]))))

# --- camera: orbit center damped toward the agents' centroid ---

(defn follow-camera [dt]
  (var sx 0)
  (var sz 0)
  (each a agents
    (let [p (fbl.ent/get-pos (a :id))]
      (set sx (+ sx (p 0)))
      (set sz (+ sz (p 2)))))
  (let [n (length agents)]
    (when (> n 0)
      (let [tx (/ sx n)
            tz (/ sz n)
            fade (- 1 (math/exp (* -3 dt)))]
        (put cam-center 0 (+ (cam-center 0) (* (- tx (cam-center 0)) fade)))
        (put cam-center 2 (+ (cam-center 2) (* (- tz (cam-center 2)) fade)))
        (fbl.camera/update! {:center [(cam-center 0) 0 (cam-center 2)]})))))

# --- picking: screen ray -> y = 0 plane ---

(defn send-agents [x z]
  (set click-marker [x 0.02 z])
  (var i 0)
  (while (< i (length agents))
    (let [a (get agents i)]
      (when (not (and probe (= i 0)))  # probe agent 0 stays scripted
        (set-path a [x 0.1 z])))
    (++ i)))

(defn handle-click []
  (when (fbl.input/just-pressed? :send)
    (let [ray (fbl.camera/screen-ray)
          p (ray :pos)
          d (ray :dir)]
      (when (< (d 1) -0.001)
        (let [t (/ (- 0 (p 1)) (d 1))]
          (send-agents (+ (p 0) (* t (d 0))) (+ (p 2) (* t (d 2)))))))))

# --- spawn ---

(defn spawn-level []
  # One level soup: navmesh bake source (statics only, never crates).
  (let [soup @{:verts @[] :tris @[]}]
    (soup-plane soup 0 0 0 floor-half floor-half)
    (each o obstacles
      (soup-box soup (o 0) (o 1) (o 2) (o 3) (o 4) (o 5)))
    (fbl.nav/bake! [soup] {:radius 0.4}))

  # Static bodies mirror the soup (floor slab + per-obstacle boxes).
  (fbl.phys/body-add! {:origin :level :shape {:kind :box :size [floor-half 0.5 floor-half]}
                       :pos [0 -0.5 0] :motion :static :friction 0.5 :restitution 0})
  (each o obstacles
    (fbl.phys/body-add! {:origin :level :shape {:kind :box :size [(o 3) (o 4) (o 5)]}
                         :pos [(o 0) (o 1) (o 2)] :motion :static}))

  # Dynamic crates: pushable, NEVER in the bake.
  (each p crate-pos
    (let [id (fbl.phys/body-add! {:origin :crates
                                 :shape {:kind :box :size [crate-h crate-h crate-h]}
                                 :pos p :mass crate-mass
                                 :restitution 0.05 :friction 0.6
                                 :angular-damping 0.8})]
      (array/push crate-ids id)
      (put crate-set id true)))

  # Agents: engine CharacterVirtuals driven along navmesh corners.
  (var i 0)
  (while (< i agent-count)
    (let [spawn (if (and probe (= i 0)) probe-spawn (or (fbl.nav/random-point) [3 0.1 0]))
          id (fbl.phys/character-new! {:origin :agents
                                       :pos [(spawn 0) (+ (spawn 1) agent-half agent-radius) (spawn 2)]
                                       :half-height agent-half :radius agent-radius
                                       :max-slope-deg 50 :mass 20 :max-strength 300})
          a @{:id id
              :idx i
              :speed (if (and probe (= i 0)) 2.6 (agent-speeds i))
              :color (agent-colors i)
              :path @[]
              :wp 0
              :goal nil
              :probe (and probe (= i 0))}]
      (array/push agents a)
      (when (and probe (= i 0)) (set-path a probe-goal)))
    (++ i)))

# --- draw ---

(defn draw-scene []
  (fbl.draw/plane! [0 0 0] [floor-half floor-half] col-floor)
  (each o obstacles
    (fbl.draw/cube! [(o 0) (o 1) (o 2)] [(o 3) (o 4) (o 5)] col-obstacle)
    (fbl.draw/cube-wires! [(o 0) (o 1) (o 2)] [(o 3) (o 4) (o 5)] col-obstacle-wire))
  # Crates tumble: fbl.draw/cube! takes the rotation quaternion.
  (each id crate-ids
    (let [p (fbl.ent/get-pos id)
          r (fbl.ent/get-rot id)]
      (fbl.draw/cube! p [crate-h crate-h crate-h] col-crate r)
      (fbl.draw/cube-wires! p [crate-h crate-h crate-h] col-crate-wire r)))
  (each a agents
    (let [p (fbl.ent/get-pos (a :id))
          path (a :path)
          n (length path)]
      (fbl.draw/cylinder! [(p 0) (- (p 1) agent-half) (p 2)]
                          agent-half agent-radius (a :color))
      (var i (a :wp))
      (while (< (+ i 1) n)
        (fbl.draw/line! (path i) (path (+ i 1)) (a :color))
        (++ i))
      (when-let [g (a :goal)]
        (fbl.draw/sphere-wires! [(g 0) 0.35 (g 2)] 0.25 (a :color)))))
  (when click-marker
    (fbl.draw/sphere-wires! click-marker 0.4 col-click)))

(defn draw-hud []
  (fbl.draw/text!
    "nav-physics: left-click moves agents; crates push (walk into them)"
    12 12 17 col-hud)
  (let [s (fbl.render/stats)]
    (fbl.draw/text!
      (string "FPS " (s :fps) "  agents " (length agents) "  crates " (length crate-ids))
      12 36 17 col-hud)))

(defn probe-log []
  (when (and probe (= 0 (mod (fbl.game/frame) 60)))
    (let [p (fbl.ent/get-pos (get (get agents 0) :id))
          c (fbl.phys/body-pos (get crate-ids 0))]
      (print "agent0: " (string/format "%.2f %.2f %.2f" (p 0) (p 1) (p 2))
             " crate0: " (string/format "%.2f" (c 0))))))

(defn world-update [arg]
  (handle-click)
  (each a agents (step-agent a))
  (follow-camera (arg :delta))
  (draw-scene)
  (draw-hud)
  (probe-log))

(fbl.scene/register! {:world {:create (fn []
                                        (fbl.camera/set-mode! :orbit {:center [0 0 0] :distance 55})
                                        (set probe (navphysics/probe))
                                        (set dbg (navphysics/debug))
                                        (spawn-level))
                              :update world-update}})

(fbl.scene/switch! :world)

(print "nav-physics scripts ok: janet " janet/version)
