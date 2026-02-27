# Procedural Animation 2D — Godot 3 Plugin

A mini 2D animation studio built into the Godot 3 editor.
Create skeletons, pose bones, set keyframes on a visual timeline, use FABRIK IK,
and add spring/jiggle dynamics — all without leaving Godot.

---

## Features

| Category | What's included |
|---|---|
| **Skeleton Builder** | Add `ProcSkeleton2D` + `ProcBone2D` nodes; full parent/child hierarchy |
| **Viewport Gizmos** | Bone octagon shapes drawn over the 2D viewport; click to select, drag to pose |
| **Tools** | Select, Add Bone, Pose, IK (switchable from toolbar) |
| **Timeline** | Scrollable keyframe timeline per bone property; zoom in/out; click ruler to scrub |
| **Keyframes** | Click ⬦ Key to insert pose at any frame; right-click to delete; diamonds on timeline |
| **Interpolation** | Linear interpolation between keyframes for position, rotation, scale |
| **Playback** | Play / Pause / Stop / Loop with real-time preview in editor |
| **Multiple Clips** | Create unlimited animation clips per skeleton (Idle, Walk, Jump…) |
| **FABRIK IK** | Full forward-and-backward reaching IK; also analytic two-bone and CCD solvers |
| **IK Target node** | `IKTarget2D` — a draggable marker that drives IK toward its position |
| **Spring Dynamics** | Per-bone angular spring with stiffness, damping, mass, gravity, max-angle |
| **Export** | Export any clip to Godot's built-in `AnimationPlayer` with one click |
| **Demo Rig** | `demo/demo_skeleton.gd` — spawns a full humanoid + tail skeleton instantly |

---

## Installation

1. Copy the `addons/proc_anim_2d/` folder into your project's `addons/` directory.
2. In Godot: **Project → Project Settings → Plugins → Procedural Animation 2D → Enable**.
3. The **Proc Anim 2D** panel appears at the bottom of the editor.

---

## Quick Start

### 1. Create a Skeleton
- Click **New Skeleton** in the bottom panel toolbar.
  A `ProcSkeleton2D` node is added to your scene.

### 2. Add Bones
- Switch to **Add Bone** tool (or press **B**).
- Click anywhere in the 2D viewport to place bones.
  Child bones are automatically parented to the selected bone.
- Or use the **+ Bone** button in the Bone Tree panel.

### 3. Pose & Keyframe
- Switch to **Pose** tool (P).
- Drag bones in the viewport to the desired pose.
- Scrub the timeline to the desired frame.
- Click **⬦ Key** to record the pose.

### 4. Play
- Click **▶** to preview. The skeleton animates in the editor viewport.

### 5. IK
- Select a tip bone → enable **IK Tip** in the Properties panel.
- Add an `IKTarget2D` node to your scene and set its `NodePath` on the bone.
- The solver runs automatically.

### 6. Spring Bones
- Enable **Spring** on any bone in the Properties panel.
- Tune **Stiffness**, **Damping**, **Mass**, and **Gravity**.
- Spring runs at runtime (and can be previewed with the Play button).

### 7. Export
- Click **Export → AnimationPlayer** to bake the clip into a standard Godot `Animation`.

---

## Node Reference

### `ProcSkeleton2D` (extends Node2D)
| Property | Type | Description |
|---|---|---|
| `clips` | Array | List of `AnimClip` resources |
| `current_clip_index` | int | Active clip |

| Method | Description |
|---|---|
| `add_clip(name)` | Create a new AnimClip |
| `get_current_clip()` | Return active AnimClip |
| `get_all_bones()` | Return flat list of all ProcBone2D children |
| `get_bone_by_name(n)` | Find a bone by name |
| `set_pose_keyframe(frame)` | Record all bone transforms as a keyframe |
| `play(loop)` / `pause()` / `stop()` / `seek(frame)` | Playback control |
| `solve_ik(tip_bone, target_pos, iterations)` | Run FABRIK IK |

### `ProcBone2D` (extends Node2D)
| Property | Description |
|---|---|
| `bone_length` | Length in pixels |
| `bone_color` | Editor display color |
| `ik_enabled` | Mark this bone as an IK chain tip |
| `ik_target` | NodePath to an IKTarget2D |
| `spring_enabled` | Enable angular spring dynamics |
| `spring_stiffness` | Spring constant (N/rad) |
| `spring_damping` | Damping coefficient |
| `spring_mass` | Inertial mass |
| `spring_gravity` | World gravity vector applied to spring |
| `spring_max_angle` | Max deviation in degrees |

### `IKTarget2D` (extends Node2D)
Drag this node in the scene; any bone with `ik_target` pointing to it will
solve IK toward its position automatically each frame.

---

## Architecture

```
plugin.gd               ← EditorPlugin entry point; viewport gizmos & input
nodes/
  proc_skeleton_2d.gd   ← Skeleton node: clips, playback, IK dispatch
  proc_bone_2d.gd       ← Bone node: transform, spring state
  ik_target_2d.gd       ← Draggable IK marker
core/
  anim_clip.gd          ← Keyframe store + LERP evaluation + AnimationPlayer export
  ik_solver_2d.gd       ← FABRIK, CCD, two-bone analytic solvers
  spring_dynamics.gd    ← Standalone spring/jiggle processor
editor/
  main_panel.gd         ← Bottom panel: toolbar, layout host
  timeline_editor.gd    ← Visual keyframe timeline with ruler and scrubber
  bone_tree_panel.gd    ← Bone hierarchy Tree widget
  bone_props_panel.gd   ← Bone property inspector
demo/
  demo_skeleton.gd      ← Spawns a full humanoid rig with spring tail
```

---

## Keyboard Shortcuts (in 2D viewport when plugin is active)

| Key | Action |
|---|---|
| S | Select tool |
| B | Add Bone tool |
| P | Pose tool |
| I | IK tool |

---

## License
MIT — use freely in personal and commercial projects.
