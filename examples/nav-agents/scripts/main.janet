# Navmesh agents as a pure Janet script. The level soup bakes the
# navmesh and draws the
# level; agents wander to random walkable points and follow the
# straight-path corners around the walls/pillars.
#
# Notes:
# - fbl.draw has no line primitive: path polylines and the click-marker
#   rendering stay host debug for
#   now (goals are still drawn as wire spheres).
# - Click-to-send would need screen picking (camera unprojection); this
#   demo keeps random goals.

(import fbl/scene :as fbl.scene)
(import fbl/nav :as fbl.nav)
(import fbl/draw :as fbl.draw)
(import fbl/render :as fbl.render)

(def floor-half 20)

# Static level: two doorway walls on x = 0 (gap z in -1.5..1.5) and
# three pillars west/east. One table feeds both the nav bake and the
# draw pass — agents plan through exactly the geometry they see.
(def obstacles @[
  {:pos [0 1.2 -8] :he [0.4 1.2 6.5]}
  {:pos [0 1.2 8] :he [0.4 1.2 6.5]}
  {:pos [-10 1 -10] :he [1 1 1]}
  {:pos [-10 1 5] :he [1 1 1]}
  {:pos [10 1 -5] :he [1 1 1]}])

(def agent-speeds @[2.0 2.6 1.6 2.2 1.8 2.4])
(def agent-colors @[[214 48 49]  [211 152 32]  [155 89 182]
                    [214 68 178] [46 204 113]  [52 152 219]])
(def col-wall [110 110 110])
(def col-wall-wire [70 70 70])
(def col-floor [35 120 60])
(def col-goal [246 246 246])
(def col-hud [35 45 55])

(defn soup-plane [verts tris pos he]
  (let [base (/ (length verts) 3)
        x0 (- (pos 0) (he 0))
        x1 (+ (pos 0) (he 0))
        z0 (- (pos 2) (he 1))
        z1 (+ (pos 2) (he 1))]
    (array/push verts x0 (pos 1) z1 x1 (pos 1) z1 x1 (pos 1) z0 x0 (pos 1) z0)
    (array/push tris base (+ base 1) (+ base 2) base (+ base 2) (+ base 3))))

(defn soup-box [verts tris pos he]
  # Axis-aligned box, 8 verts, upward-facing top and outward faces.
  (let [base (/ (length verts) 3)
        idx (fn [n] (+ base n))
        corners @[]]
    (each [sx sy sz] [[-1 -1 -1] [1 -1 -1] [1 -1 1] [-1 -1 1]
                      [-1 1 -1] [1 1 -1] [1 1 1] [-1 1 1]]
      (array/push corners [(+ (pos 0) (* sx (he 0)))
                           (+ (pos 1) (* sy (he 1)))
                           (+ (pos 2) (* sz (he 2)))]))
    (each c corners (array/push verts (c 0) (c 1) (c 2)))
    # top, -Z, +Z, -X, +X (the bake only needs up-facing ground; the
    # walls' sides are marked unwalkable by Recast's slope check anyway)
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

(defn bake-level []
  (let [verts @[]
        tris @[]]
    (soup-plane verts tris [0 0 0] [floor-half floor-half])
    (each o obstacles (soup-box verts tris (o :pos) (o :he)))
    (fbl.nav/bake! [{:verts verts :tris tris}] {:radius 0.3})))

# Agents: pos, path (array of [x y z]), next waypoint index, goal.
(var agents @[])

(defn send-agent [agent goal]
  (let [path (fbl.nav/find-path (agent :pos) goal)]
    (put agent :goal (if path goal nil))
    (put agent :path (if path (array/slice path 1) @[]))
    (put agent :wp 0)))

(defn wander [agent]
  (var tries 0)
  (while (< tries 8)
    (let [goal (fbl.nav/random-point)]
      (when goal
        (send-agent agent goal)
        (when (agent :goal) (break))))
    (++ tries)))

(defn spawn-agents []
  (set agents @[])
  (each speed agent-speeds
    (let [start (fbl.nav/random-point)
          a @{:pos (if start (array ;start) (array 0 0 0)) :path @[] :wp 0
             :speed speed
             :arrive 0.25 :goal nil}]
      (wander a)
      (array/push agents a))))

(defn agents-update [arg]
  (let [dt (arg :delta)]
    (each a agents
      (let [path (a :path)]
        (if (empty? path)
          (wander a)
          (do
            (let [wp (path (a :wp))
                  pos (a :pos)
                  dx (- (wp 0) (pos 0))
                  dz (- (wp 2) (pos 2))
                  dist (math/sqrt (+ (* dx dx) (* dz dz)))]
              (if (< dist (a :arrive))
                (do
                  (put a :wp (+ 1 (a :wp)))
                  (when (>= (a :wp) (length path))
                    (put a :path @[])
                    (put a :goal nil)
                    (wander a)))
                (let [move (min (* (a :speed) dt) dist)]
                  (put pos 0 (+ (pos 0) (* (/ dx dist) move)))
                  (put pos 2 (+ (pos 2) (* (/ dz dist) move))))))))))))

(defn agents-draw []
  (fbl.draw/grid! 40 1)
  (fbl.draw/plane! [0 0 0] [floor-half floor-half] col-floor)
  (each o obstacles
    (fbl.draw/cube! (o :pos) (o :he) col-wall)
    (fbl.draw/cube-wires! (o :pos) (o :he) col-wall-wire))
  (loop [[i a] :pairs agents
         :let [pos (a :pos)
               goal (a :goal)]]
    (when goal
      (fbl.draw/sphere-wires! [(goal 0) 0.35 (goal 2)] 0.25 col-goal))
    (fbl.draw/cylinder! [(pos 0) 0 (pos 2)] 0.5 0.3 (agent-colors i))))

(defn world-update [arg]
  (agents-update arg)
  (agents-draw)
  (fbl.draw/text!
    "nav-agents: agents wander the navmesh and route around obstacles"
    12 12 17 col-hud)
  (let [s (fbl.render/stats)]
    (fbl.draw/text! (string "FPS " (s :fps)) 12 36 17 col-hud)))

(fbl.scene/register! {:world {:create (fn []
                                        # Bake errors surface as engine
                                        # errors with Recast's log.
                                        (bake-level)
                                        (spawn-agents))
                              :update world-update
                              :destroy (fn []
                                         (set agents @[]))}})

(fbl.scene/switch! :world)

(print "nav-agents scripts ok: janet " janet/version)
