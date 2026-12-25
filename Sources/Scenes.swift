import AppKit

extension ReelArt {
    // MARK: - Scene 1: MASSIVE WW2 B-17 Airstrike (Reel 00:04.0–00:07.3 1:1!)

    func airstrike(_ p: CGFloat) {
        let cs = cowboyScale
        // 0.00–0.16: Walkie-talkie call
        if p < 0.16 {
            drawCowboy(at: feet, direction: facing, scale: cs, mood: .shouting, pose: .radio)
            speech("Air Support, come in!", from: feet.offset(-facing * 10 * cs, 118 * cs), dx: -facing * 72)
            return
        }
        // 0.16–0.30: Cowboy panics, yells "TAKE COVER!!!" in bold red, and sprints off-screen!
        if p < 0.30 {
            let runT = (p - 0.16) / 0.14
            let runDir: CGFloat = -facing // sprint away from Codex's bombing zone toward nearest edge
            let offX = runDir > 0 ? (bounds.width - feet.x + 80) : -(feet.x + 80)
            let curX = feet.x + offX * smooth(runT)
            let curFeet = pt(curX, feet.y + abs(sin(runT * 20)) * 5)
            drawCowboy(at: curFeet, direction: runDir, scale: cs, mood: .shouting, pose: .panicRun(runT * 24))
            speech("TAKE COVER!!!", from: curFeet.offset(-runDir * 10 * cs, 116 * cs),
                   dx: -runDir * 44, size: 15.5, accent: red, urgent: true)
            return
        }

        let time = (p - 0.30) / 0.70
        let scale = min(1.22, max(0.76, bounds.width / 800))
        let flight: [(yFrac: CGFloat, baseWidth: CGFloat, delay: CGFloat)] = [
            (0.84, 375, 0.00),
            (0.58, 400, 0.13),
            (0.78, 365, 0.27)
        ]

        func planePos(_ i: Int, _ t: CGFloat) -> CGPoint {
            let xFrac = (t - flight[i].delay) / 0.64
            let margin = 235 * scale
            return pt(-margin + (bounds.width + margin * 2) * xFrac,
                      bounds.height * flight[i].yFrac + 5 * sin(xFrac * 5.5 + CGFloat(i)))
        }

        // 16 bombs raining generously across Codex's output area
        let drops: [(plane: Int, release: CGFloat, tx: CGFloat, ty: CGFloat)] = [
            (0, 0.09, 0.14, 0.24), (0, 0.13, 0.26, 0.44), (0, 0.17, 0.36, 0.28),
            (0, 0.21, 0.48, 0.38), (0, 0.25, 0.58, 0.20),
            (1, 0.22, 0.18, 0.34), (1, 0.27, 0.31, 0.16), (1, 0.32, 0.42, 0.46),
            (1, 0.37, 0.53, 0.26), (1, 0.42, 0.64, 0.36), (1, 0.46, 0.22, 0.52),
            (2, 0.36, 0.15, 0.18), (2, 0.41, 0.34, 0.32), (2, 0.46, 0.46, 0.18),
            (2, 0.51, 0.56, 0.42), (2, 0.55, 0.28, 0.26)
        ]

        // Cumulative screen shake & warm impact flash from detonating bombs
        var shakeAmp: CGFloat = 0
        var flashAlpha: CGFloat = 0
        for drop in drops where time >= drop.release {
            let fall: CGFloat = drop.plane == 1 ? 0.145 : 0.18
            let impactAge = time - drop.release - fall
            if impactAge >= 0 && impactAge < 0.09 {
                let pulse = 1 - smooth(impactAge / 0.09)
                shakeAmp += 5.8 * pulse
                flashAlpha += 0.05 * pulse
            }
        }
        shakeAmp = min(13.0, shakeAmp)
        let shakeX = shakeAmp * sin(time * 290)
        let shakeY = shakeAmp * 0.78 * cos(time * 340)

        local(pt(shakeX, shakeY)) {
            if flashAlpha > 0.005 {
                c.setFillColor(color(0xFF9436, min(0.13, flashAlpha)))
                c.fill(bounds.insetBy(dx: -18, dy: -18))
            }
            for (i, drop) in drops.enumerated() where time >= drop.release {
                let start = planePos(drop.plane, drop.release).offset(10 * scale, -18 * scale)
                let end = pt(bounds.width * drop.tx, bounds.height * drop.ty)
                let fall: CGFloat = drop.plane == 1 ? 0.145 : 0.18
                let age = (time - drop.release) / fall
                if age < 1 {
                    func bombPt(_ f: CGFloat) -> CGPoint {
                        pt(start.x + (end.x - start.x) * f, start.y + (end.y - start.y) * f * f)
                    }
                    let here = bombPt(age)
                    let prev = bombPt(max(0, age - 0.10))
                    stroke(path([prev, here]), color(0xDFE8F4, 0.44), 1.4)
                    let dirAngle = atan2(here.y - prev.y, here.x - prev.x)
                    drawFallingBomb(here, scale: scale, angle: dirAngle)
                } else {
                    let life = min(0.38, 1 - drop.release - fall)
                    if life > 0.02 {
                        drawReelFireball(end, age: (time - drop.release - fall) / life, seed: i, scale: scale)
                    }
                }
            }

            // Huge bombers flying above smoke/bombs with soft cast shadow
            for i in flight.indices {
                let t = (time - flight[i].delay) / 0.64
                if t > -0.15 && t < 1.18 {
                    drawMassiveB17(planePos(i, time), width: flight[i].baseWidth * scale, phase: time * 55 + CGFloat(i))
                }
            }

            // Cowboy jogs casually back in from cover once bombing clears
            if time > 0.82 {
                let backT = smooth((time - 0.82) / 0.18)
                let runDir: CGFloat = -facing
                let offX = runDir > 0 ? (bounds.width - feet.x + 80) : -(feet.x + 80)
                let curX = feet.x + offX * (1 - backT)
                let pose: Pose = backT < 0.92 ? .panicRun((1 - backT) * 16) : .relaxed
                drawCowboy(at: pt(curX, feet.y), direction: facing, scale: cs, mood: .smirk, pose: pose)
            }
        }
    }

    // Exact 1:1 match to reel 00:06.5–00:07.1 B-17 bomber silhouette & shading.
    private func drawMassiveB17(_ center: CGPoint, width: CGFloat, phase: CGFloat) {
        let s = width / 340.0
        local(center, scale: s) {
            local(pt(4, -14)) {
                c.saveGState()
                c.setAlpha(0.30)
                drawB17Silhouette(fillPaint: color(0x000000))
                c.restoreGState()
            }

            let upperWing = path([pt(-8, 16), pt(2, 42), pt(28, 42), pt(38, 16)])
            upperWing.closeSubpath()
            fill(upperWing, color(0x36451E))
            stroke(upperWing, color(0x232D12), 1.4)
            fill(ellipse(pt(36, 26), 14, 10), color(0x8FA9B8), border: 1.2, borderColor: color(0x465864))
            fill(ellipse(pt(39, 28), 6, 4), color(0xCBE0EC, 0.65))

            let tail = path([
                pt(-158, 8), pt(-144, 70), pt(-126, 70), pt(-112, 14)
            ])
            tail.closeSubpath()
            fill(tail, color(0x52672D))
            stroke(tail, color(0x33411B), 1.4)
            stroke(path([pt(-143, 14), pt(-136, 66)]), color(0x3A4A1F, 0.65), 1.6)
            let hStab = path([pt(-168, -4), pt(-152, 8), pt(-122, 6), pt(-134, -6)])
            hStab.closeSubpath()
            fill(hStab, color(0x36451E))

            let body = CGMutablePath()
            body.move(to: pt(-158, 10))
            body.addLine(to: pt(-110, 15))
            body.addLine(to: pt(124, 19))
            body.addQuadCurve(to: pt(154, 8), control: pt(146, 18))
            body.addLine(to: pt(154, -11))
            body.addQuadCurve(to: pt(120, -18), control: pt(144, -18))
            body.addLine(to: pt(-94, -15))
            body.addLine(to: pt(-158, -6))
            body.closeSubpath()
            fill(body, color(0x5A7032))

            c.saveGState()
            c.addPath(body)
            c.clip()
            fill(box(-162, -22, 326, 18, 0), color(0x495C28, 0.72))
            fill(box(-162, 11, 326, 10, 0), color(0x6B833D, 0.45))
            c.restoreGState()
            stroke(body, color(0x2F3D19), 1.4)

            let cockpit = box(92, 15, 34, 11, 5)
            fill(cockpit, color(0x9BCBE3), border: 1.4, borderColor: color(0x4A636E))
            stroke(path([pt(109, 16), pt(109, 25)]), color(0x55717E), 1.3)

            let nose = ellipse(pt(147, -1), 19, 15.5)
            fill(nose, color(0x9BCBE3))
            c.saveGState()
            c.addPath(nose)
            c.clip()
            fill(ellipse(pt(142, -11), 20, 10), color(0x75A4BC, 0.55))
            fill(ellipse(pt(153, 5), 8, 5), color(0xD8EFFA, 0.65))
            c.restoreGState()
            stroke(nose, color(0x54788A, 0.8), 1.4)
            stroke(path([pt(132, -15), pt(132, 14)]), color(0x3D4E21), 2.2)

            fill(ellipse(pt(-76, -1), 15.5, 15.5), color(0x22304F))
            let star = CGMutablePath()
            for k in 0..<10 {
                let r: CGFloat = k.isMultiple(of: 2) ? 12.2 : 5.0
                let a = CGFloat(k) * .pi / 5 - .pi / 2
                let p = pt(-76 + cos(a) * r, -1 + sin(a) * r)
                if k == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.closeSubpath()
            fill(star, color(0xF3F6FA))

            for dot in [pt(-114, 1), pt(-99, 2), pt(54, 4), pt(66, 3), pt(78, 4)] {
                fill(ellipse(dot, 3.0, 2.4), color(0xDCE6D8, 0.85), border: 0.9, borderColor: color(0x33411B))
            }

            let nearWing = path([
                pt(-22, -4), pt(-34, -76), pt(8, -76), pt(38, -4)
            ])
            nearWing.closeSubpath()
            fill(nearWing, color(0x52672D))
            c.saveGState()
            c.addPath(nearWing)
            c.clip()
            fill(path([pt(-36, -76), pt(-22, -4), pt(-8, -4), pt(-18, -76)]), color(0x415223, 0.65))
            c.restoreGState()
            stroke(nearWing, color(0x313F1A), 1.5)
            stroke(path([pt(-22, -4), pt(38, -4)]), color(0x313F1A), 1.8)

            for (idx, pod) in [pt(24, -24), pt(8, -54)].enumerated() {
                fill(box(pod.x - 16, pod.y - 7.5, 38, 15, 5), color(0x2F3B1B))
                fill(box(pod.x + 15, pod.y - 6.5, 8, 13, 3), color(0x1E2611))
                drawPropBlur(at: pt(pod.x + 26, pod.y), height: 26, phase: phase + CGFloat(idx) * 2.1)
            }
        }
    }

    private func drawB17Silhouette(fillPaint: CGColor) {
        let s = CGMutablePath()
        s.addLines(between: [
            pt(-158, 10), pt(-144, 70), pt(-126, 70), pt(-112, 16),
            pt(-8, 16), pt(2, 42), pt(28, 42), pt(38, 18),
            pt(126, 19), pt(164, 0), pt(150, -16), pt(38, -14),
            pt(8, -76), pt(-34, -76), pt(-22, -14), pt(-158, -6)
        ])
        s.closeSubpath()
        fill(s, fillPaint)
    }

    private func drawPropBlur(at center: CGPoint, height: CGFloat, phase: CGFloat) {
        fill(ellipse(center, 3.6, height * 0.54), color(0xCED7E0, 0.36))
        let blade = height * (0.28 + 0.22 * abs(sin(phase)))
        stroke(path([center.offset(0, -blade), center.offset(0, blade)]), color(0x252A30, 0.52), 1.6)
    }

    private func drawFallingBomb(_ center: CGPoint, scale: CGFloat, angle: CGFloat) {
        local(center, scale: scale, angle: angle) {
            fill(box(-12, -3.2, 6, 6.4, 1), color(0xDDE4EC, 0.92))
            fill(ellipse(pt(2, 0), 8.5, 3.8), color(0x262930))
            fill(ellipse(pt(4, 1), 3.5, 1.2), color(0x737B8A, 0.65))
        }
    }

    // Matches reel 00:06.5–00:07.1: crisp comic translucent red/orange/gold circles + clustered dark smoke puffs + colorful sparks!
    private func drawReelFireball(_ at: CGPoint, age: CGFloat, seed: Int, scale: CGFloat) {
        guard age < 1 else { return }
        let baseR = CGFloat(54 + (seed * 13) % 30) * scale
        let smokeFade = smooth(age * 3.5) * (1 - smooth((age - 0.55) / 0.45))

        // Billowing clustered dark charcoal smoke puffs drifting up behind the blast
        for i in 0..<5 {
            let ph = CGFloat(i * 19 + seed * 11)
            let sx = cos(ph) * baseR * (0.30 + age * 0.38)
            let sy = baseR * (0.26 + age * 1.18) + CGFloat(i) * 5 * scale
            let sr = baseR * (0.36 + 0.30 * age)
            fill(ellipse(at.offset(sx, sy), sr, sr), color(0x3D4048, 0.46 * smokeFade))
        }

        // Flying colorful debris/sparks (matching reel 00:06.5–00:06.8 flecks)
        if age < 0.72 {
            let dfade = 1 - smooth(age / 0.72)
            let sparkColors = [color(0xFF5238, 0.75 * dfade), color(0xFFD24C, 0.75 * dfade), color(0xB8C0CC, 0.62 * dfade)]
            for k in 0..<8 {
                let a = CGFloat(k) * 0.82 + CGFloat(seed) * 1.3
                let dist = baseR * (0.45 + age * 1.72) * (0.75 + 0.25 * sin(a * 5))
                let p1 = at.polar(a, dist)
                stroke(path([p1, p1.polar(a, 6.5 * scale)]), sparkColors[k % sparkColors.count], 1.8)
            }
        }

        let light = 1 - smooth((age - 0.34) / 0.48)
        guard light > 0 else { return }
        let swell = 0.28 + 0.80 * smooth(age * 4.8)
        let r = baseR * swell * (1 - 0.14 * age)
        let center = at.offset(0, age * baseR * 0.22)

        // Juicy layered comic fireball matching reel 00:06.8: soft-edged crimson halo -> bright orange -> golden core
        glow(center, r * 1.06, [
            color(0xE83B2E, 0.62 * light),
            color(0xE83B2E, 0.56 * light),
            color(0xE83B2E, 0.0)
        ])
        glow(center.offset(sin(CGFloat(seed) * 2.1) * r * 0.08, cos(CGFloat(seed) * 1.7) * r * 0.06),
             r * 0.74, [
            color(0xFF7B1A, 0.78 * light),
            color(0xFF7B1A, 0.68 * light),
            color(0xFF7B1A, 0.0)
        ])
        glow(center.offset(-sin(CGFloat(seed) * 1.9) * r * 0.06, r * 0.05),
             r * 0.42, [
            color(0xFFD94A, 0.90 * light),
            color(0xFFD94A, 0.78 * light),
            color(0xFFD94A, 0.0)
        ])

        // Crisp bright impact flash at the first split-second of detonation
        if age < 0.14 {
            let f = 1 - age / 0.14
            glow(center, r * 0.85, [color(0xFFFDF0, 0.85 * f), color(0xFFE066, 0.35 * f), color(0xFF8800, 0)])
        }
    }

    // MARK: - Scene 2: Reinforcements Swarm (10 Reel Hats + "Perfect. See you soon." + Rapid-Fire Mayhem!)

    func reinforcements(_ p: CGFloat) {
        let crew: [(x: CGFloat, y: CGFloat, hat: Hat, line: String)] = [
            (-144, 152, .hardHat, "I'm here!"),
            (-66, 108, .viking, "Yes, Boss!"),
            (-146, 10, .party, ""),
            (-168, 86, .chef, ""),
            (-126, -86, .top, "I'm here!"),
            (112, 150, .crown, "Reporting in!"),
            (184, 86, .bandana, "On it!"),
            (116, 12, .blueCap, "Yes, sir!"),
            (186, -42, .redCap, ""),
            (126, -104, .sombrero, "Right away!")
        ]
        let scale = min(1.0, (bounds.width - 24) / 450, bounds.height / 430)
        let halfSpan = 195 * scale
        let cx = bounds.width > halfSpan * 2 ? limit(target.x + 28, halfSpan, bounds.width - halfSpan) : bounds.midX
        let center = pt(cx, max(target.y + 18, 152 * scale))
        var labels: [(String, CGPoint)] = []
        local(center, scale: scale) {
            var impacts: [(CGPoint, CGFloat)] = []
            for (i, helper) in crew.enumerated() {
                let n = CGFloat(i)
                let t = (p - n * 0.022) / (1 - n * 0.022)
                guard t > 0 else { continue }
                let enter = 1 - pow(1 - limit(t / 0.24), 3)
                let exit = smooth((t - 0.84) / 0.16)
                let dir: CGFloat = helper.x < 0 ? 1 : -1
                let x = helper.x - dir * (1 - enter + exit) * 320
                let run = (1 - enter + exit) * 20
                let at = pt(x + 5 * sin(t * 16 + n), helper.y + abs(sin(34 * t + n)) * (run + 4))
                let isRunningIn = enter < 0.99
                let isRetreating = t >= 0.80
                let hit = pt(CGFloat((i * 5) % 5 - 2) * 34, CGFloat((i * 3) % 7 - 3) * 24)
                if isRunningIn || isRetreating {
                    let runDir: CGFloat = isRetreating ? -dir : dir
                    drawCowboy(at: at, direction: runDir, scale: 0.72, mood: isRetreating ? .smirk : .angry,
                               pose: .panicRun(t * 28 + n), hat: helper.hat)
                } else {
                    let activeFade = 1 - smooth((t - 0.74) / 0.06)
                    let cycle = (t * 4.2 + n * 0.29).truncatingRemainder(dividingBy: 1)
                    let wind = smooth(cycle / 0.42) * (1 - smooth((cycle - 0.82) / 0.18)) * activeFade
                    let snap = smooth((cycle - 0.42) / 0.18) * wind
                    drawCowboy(at: at, direction: dir, scale: 0.72, mood: .angry,
                               pose: .lash(wind: wind, snap: snap, hit: hit), hat: helper.hat, tap: 2)
                    if activeFade > 0.3 { impacts.append((hit, (cycle - 0.60) / 0.36)) }
                }
                if !helper.line.isEmpty && t > 0.22 && t < 0.78 {
                    labels.append((helper.line, center.offset(at.x * scale, (at.y + 82) * scale)))
                }
            }
            for (hit, age) in impacts { burst(hit, age, scale: 0.66, label: "crack!") }
        }
        for (text, tip) in labels {
            speech(text, from: tip, rise: 10 * scale, size: 11.5 * scale)
        }
        drawCowboy(at: feet, direction: facing, scale: cowboyScale, mood: p < 0.32 ? .smirk : .shouting)
        if p < 0.28 {
            speech("Perfect. See you soon.", from: feet.offset(facing * 10 * cowboyScale, 118 * cowboyScale), dx: facing * 74, size: 13.5)
        } else if p > 0.62 && p < 0.88 {
            speech("Faster!", from: feet.offset(facing * 10 * cowboyScale, 118 * cowboyScale), dx: facing * 42, size: 14.5)
        }
    }

    // MARK: - Scene 3: Wild West Horse Duel vs Codex (Reel 00:13.0–00:18.4 1:1!)

    // Articulated flat-shaded cartoon horse: bends knees when galloping (00:13.4, 00:14.2, 00:14.6),
    // snaps to deadpan vertical legs with white-rimmed hooves when stopped (00:15.2, 00:18.0)!
    private func drawReelHorse(brown: Bool, gallop: CGFloat, phase: CGFloat) {
        let coat = color(brown ? 0x8A522B : 0xDCE5EB)
        let mane = color(brown ? 0x291810 : 0x99A5AE)
        let saddle = color(brown ? 0x3E2312 : 0x353B45)

        // Sweeping curved dark tail (streams slightly more when galloping)
        let tail = path([pt(-44, 58)])
        tail.addQuadCurve(to: pt(-64 - gallop * 10, 24 + gallop * 8), control: pt(-66 - gallop * 6, 56))
        stroke(tail, ink, 8.2)
        stroke(tail, brown ? color(0x52301C) : mane, 4.6)

        // 4 legs: articulated gallop stride blending smoothly into straight standing legs
        let baseX: [CGFloat] = [-35, -21, 20, 34]
        for (i, lx) in baseX.enumerated() {
            let isFront = i >= 2
            let stride = sin(phase + (isFront ? 0.0 : .pi) + (i.isMultiple(of: 2) ? 0.0 : 0.7))
            let swing = gallop * stride
            if gallop < 0.05 {
                fill(box(lx - 4.2, 4, 8.4, 42, 2.2), coat, border: 2.0)
                fill(box(lx - 5.2, 0, 10.4, 5.5, 2.2), ink, border: 1.4, borderColor: cream)
            } else {
                let hipP = pt(lx, 44)
                let kneeP = pt(lx + swing * 12 + (isFront ? 4 : -4) * gallop, 23 + max(0, swing) * 6)
                let footP = pt(lx + swing * 18, max(2, 4 + max(0, swing) * 14))
                let legPath = path([hipP, kneeP, footP])
                stroke(legPath, ink, 11.4)
                stroke(legPath, coat, 7.4)
                fill(ellipse(footP, 5.2, 3.2), ink, border: 1.4, borderColor: cream)
            }
        }

        // Smooth rounded oval barrel body + seamless neck join
        fill(ellipse(pt(0, 56), 49, 20), coat, border: 2.1)

        let neck = CGMutablePath()
        neck.move(to: pt(24, 58))
        neck.addQuadCurve(to: pt(44, 102), control: pt(30, 86))
        neck.addQuadCurve(to: pt(72, 88), control: pt(62, 102))
        neck.addQuadCurve(to: pt(65, 76), control: pt(74, 80))
        neck.addLine(to: pt(47, 81))
        neck.addQuadCurve(to: pt(42, 48), control: pt(46, 62))
        neck.closeSubpath()
        fill(neck, coat, border: 2.1)
        fill(ellipse(pt(33, 56), 13, 12), coat)

        let manePath = path([pt(24, 65), pt(34, 88), pt(43, 102)])
        stroke(manePath, mane, 5.5)

        let ear = path([pt(40, 99), pt(44, 113), pt(51, 99)])
        ear.closeSubpath()
        fill(ear, coat, border: 1.9)
        fill(ellipse(pt(53, 91), 2.4, 2.4), ink)
        fill(ellipse(pt(66, 84), 1.4, 1.4), ink)

        fill(box(-15, 70, 30, 10, 3.5), saddle, border: 1.9)
        stroke(path([pt(-14, 70), pt(14, 70)]), color(0xC69A6B, 0.7), 1.4)
    }

    private func drawTumbleweed(_ center: CGPoint, angle: CGFloat, scale: CGFloat) {
        local(center, scale: scale, angle: angle) {
            fill(ellipse(.zero, 15, 14), color(0x9E7B4F, 0.30))
            for i in 0..<7 {
                let a = CGFloat(i) * (.pi / 3.5)
                let twig = CGMutablePath()
                twig.move(to: pt(cos(a) * 14, sin(a) * 13))
                twig.addQuadCurve(to: pt(cos(a + 2.3) * 13, sin(a + 2.3) * 12),
                                  control: pt(cos(a + 1.1) * 5, sin(a + 1.1) * 5))
                stroke(twig, i.isMultiple(of: 2) ? color(0x7A5934) : color(0xB89260), 1.8)
            }
            stroke(ellipse(.zero, 13.5, 12.5), color(0x634525, 0.75), 1.4)
        }
    }

    private func drawFlatRevolver(_ center: CGPoint, angle: CGFloat = 0, scale: CGFloat = 1) {
        local(center, scale: scale, angle: angle) {
            let grip = path([pt(5, -2), pt(11, -12), pt(17, -10), pt(12, 0)])
            grip.closeSubpath()
            fill(grip, color(0x7B4E2D), border: 1.7)
            fill(box(-2, -1.5, 11, 8, 1.8), color(0xA4AEBA), border: 1.7)
            fill(box(-17, 1.5, 16, 4.4, 1.2), color(0xA4AEBA), border: 1.7)
        }
    }

    func duel(_ p: CGFloat) {
        let scale = min(1.05, bounds.width / 520, bounds.height / 400)
        let ground = min(max(30, feet.y - 10), bounds.height - 340 * scale)
        let leftStop = min(195, bounds.width * 0.25)
        let rightStop = bounds.width - leftStop

        // Reel timeline (matching 00:13.0–00:18.4):
        // 0.00–0.13: Brown horse gallops in under Cowboy -> Cowboy hops into saddle -> "Giddyup!"
        // 0.13–0.26: Codex rides in on white horse -> stops -> "Howdy, Whipman."
        // 0.26–0.53: Countdown 3 -> 2 -> 1 + rolling tumbleweed blowing across ground!
        // 0.53–0.65: Codex draws revolver FIRST & fires 2 "PEW!" shots!
        // 0.63–0.77: Cowboy deadpans "Enough shooting.", whips & disarms revolver HIGH over Codex's hat!
        // 0.76–0.92: Codex says "That's... against the rules." while revolver tumbles behind horse!
        // 0.92–1.00: Both ride off.
        let exitT = smooth((p - 0.92) / 0.08)

        let leftEnter = smooth(p / 0.11)
        let leftX = (-120 * scale) * (1 - leftEnter) + leftStop * leftEnter - (leftStop + 130 * scale) * exitT
        let leftGallop: CGFloat = (p < 0.11 ? (1 - leftEnter) : 0) + exitT
        let leftTrot = abs(sin(p * 110)) * min(1, leftGallop * 3) * 6 * scale

        let rightEnter = smooth((p - 0.12) / 0.12)
        let rightX = (bounds.width + 130 * scale) * (1 - rightEnter) + rightStop * rightEnter + (leftStop + 130 * scale) * exitT
        let rightGallop: CGFloat = (p >= 0.12 && p < 0.24 ? (1 - rightEnter) : 0) + exitT
        let rightTrot = abs(sin(p * 110 + 1.2)) * min(1, rightGallop * 3) * 6 * scale

        let codexDraw = smooth((p - 0.52) / 0.05)
        let cowboyWind = smooth((p - 0.62) / 0.045)
        let cowboySnap = smooth((p - 0.665) / 0.055)
        let recover = smooth((p - 0.76) / 0.08)
        let reach = cowboySnap * (1 - recover)
        let disarmed = p >= 0.715

        let leftHand = pt(-18, 118).toward(pt(-36, 146), cowboyWind).toward(pt(36, 128), cowboySnap)
            .toward(pt(-18, 118), recover)
        let gunHand = pt(-20, 126).toward(pt(-46, 134), codexDraw).toward(pt(-22, 102), recover)
        let gun = pt(rightX + (gunHand.x - 10) * scale, ground + rightTrot + (gunHand.y + 3) * scale)
        let mood: Mood = p < 0.62 ? .angry : p < 0.77 ? .shouting : .smirk
        let hit = pt(rightX - 56 * scale, ground + 137 * scale)

        // Rolling tumbleweed during the 3-2-1 Western standoff (reel 00:16.2–00:17.0!)
        if p >= 0.30 && p < 0.56 {
            let tw = (p - 0.30) / 0.26
            let twX = rightStop - 30 * scale - (rightStop - leftStop + 90 * scale) * tw
            let twY = ground + 13 * scale + abs(sin(tw * .pi * 5)) * 18 * scale
            drawTumbleweed(pt(twX, twY), angle: tw * 16, scale: scale)
        }

        if p >= 0.62 && p < 0.83 {
            let hand = pt(leftX + leftHand.x * scale, ground + leftHand.y * scale)
            lash(hand, to: hit, wind: cowboyWind * (1 - recover), snap: reach, scale: scale * 1.1)
        }

        // Draw Cowboy + Brown Horse
        shadow(pt(leftX, ground), width: 152 * scale)
        local(pt(leftX, ground + leftTrot), scale: scale) {
            drawReelHorse(brown: true, gallop: leftGallop, phase: p * 75)
            // Cowboy hops cleanly into the saddle at p = 0.05..0.10 (reel 00:13.4–00:13.8)
            let mountHop = p < 0.10 ? sin(smooth(p / 0.10) * .pi) * 26 : 0
            let hip = pt(-2, 76 + mountHop)
            let shoulder = pt(-2 + 7 * reach, 114 + mountHop)
            let head = shoulder.offset(0, 18)
            let rein = pt(26, 98 + mountHop * 0.5)
            let reins = path([rein])
            reins.addQuadCurve(to: pt(58, 80), control: pt(42, 70))
            stroke(reins, ink, 3.0)
            stroke(reins, cream, 1.4)

            let rider = path([pt(2, 34 + mountHop), pt(6, 56 + mountHop), hip, shoulder, head])
            rider.move(to: rein)
            rider.addLine(to: shoulder)
            rider.addLine(to: leftHand.offset(0, mountHop))
            body(rider, 3.2)
            if p < 0.62 || p > 0.83 { coiledWhip(leftHand.offset(0, -10 + mountHop)) }
            face(head, mood, .cowboy)
        }

        // Draw Codex + White Horse (enters at p >= 0.12)
        if p >= 0.12 {
            shadow(pt(rightX, ground), width: 152 * scale)
            local(pt(rightX, ground + rightTrot), scale: scale) {
                local(mirror: -1) {
                    drawReelHorse(brown: false, gallop: rightGallop, phase: p * 75 + 1.4)
                }
                let hip = pt(2, 76)
                let shoulder = pt(2, 114)
                let head = shoulder.offset(0, 21)
                let rein = pt(-26, 98)
                let reins = path([rein])
                reins.addQuadCurve(to: pt(-58, 80), control: pt(-42, 70))
                stroke(reins, ink, 3.0)
                stroke(reins, cream, 1.4)

                let rider = path([pt(-2, 34), pt(-6, 56), hip, shoulder, head])
                rider.move(to: rein)
                rider.addLine(to: shoulder)
                rider.addLine(to: gunHand)
                body(rider, 3.2)
                face(head, .codex, .black)
            }
        }

        // Cowboy "Giddyup!" right after mounting (reel 00:14.0–00:14.2)
        if p >= 0.08 && p < 0.18 {
            speech("Giddyup!", from: pt(leftX, ground + 174 * scale), dx: -16 * scale, size: 15 * scale)
        }

        // Codex "Howdy, Whipman." upon arrival (reel 00:15.2)
        if p >= 0.20 && p < 0.30 {
            speech("Howdy, Whipman.", from: pt(rightX, ground + 182 * scale), dx: -12 * scale, size: 14 * scale)
        }

        // Countdown 3 -> 2 -> 1 (reel 00:15.6–00:17.0)
        if p >= 0.28 && p < 0.53 {
            let phase = (p - 0.28) / 0.25 * 3
            let beat = phase - floor(phase)
            let size = 96 * scale * (0.74 + 0.26 * smooth(beat * 6) + 0.12 * sin(min(1, beat * 3) * .pi))
            comic(String(max(1, 3 - Int(phase))), pt(bounds.midX, bounds.height * 0.63), size, gold, tilt: 0)
        }

        // Codex fires 2 cheeky shots before getting disarmed
        for shotStart in [0.55 as CGFloat, 0.60 as CGFloat] where p >= shotStart && p < shotStart + 0.08 {
            let st = (p - shotStart) / 0.08
            let muzzle = gun.offset(-16 * scale, 2 * scale)
            let bulletX = muzzle.x - (rightX - leftX) * 0.85 * st
            let bulletY = muzzle.y + (shotStart > 0.58 ? 22 : -10) * scale * st
            stroke(path([pt(bulletX + 18 * scale, bulletY), pt(bulletX, bulletY)]), gold, 2.6)
            if st < 0.45 {
                fill(ellipse(muzzle, 8 * scale * (1 - st), 8 * scale * (1 - st)), gold)
                comic("PEW!", muzzle.offset(-14 * scale, 16 * scale), 12 * scale, gold, tilt: -0.12)
            }
        }

        if p >= 0.12 {
            if !disarmed {
                drawFlatRevolver(gun, angle: -0.50 * (1 - codexDraw), scale: scale * 1.15)
            } else {
                // High parabolic arc over Codex's black hat and falling down behind his horse (reel 00:17.8–00:18.4!)
                let t = limit((p - 0.715) / 0.22)
                let arcX = hit.x + 150 * scale * t
                let arcY = hit.y + 135 * scale * sin(t * .pi) - 95 * scale * t * t
                drawFlatRevolver(pt(arcX, max(ground + 6, arcY)), angle: -t * 16, scale: scale * 1.15)
            }
        }
        burst(hit, (p - 0.715) / 0.10, scale: 0.88 * scale, label: "crack!")

        if p >= 0.61 && p < 0.76 {
            speech("Enough shooting.", from: pt(leftX, ground + 174 * scale), dx: 42 * scale, size: 15 * scale)
        } else if p >= 0.76 && p < 0.92 {
            speech("That's... against the rules.", from: pt(rightX, ground + 182 * scale), dx: 12 * scale, size: 14 * scale)
        }
    }

    // MARK: - Bonus Scene 4: ULTIMATE WORLD DESTROYER (From Reel Menu 00:10.6!)

    func worldDestroyer(_ p: CGFloat) {
        let cs = cowboyScale
        let scale = min(1.15, max(0.75, bounds.width / 820))
        let btnPos = feet.offset(facing * 36 * cs, 0)

        // 0.00–0.28: Cowboy puts on shades and slams big red launch button
        if p < 0.28 {
            let press = smooth((p - 0.16) / 0.08)
            drawRedButton(at: btnPos, pressed: press)
            drawCowboy(at: feet, direction: facing, scale: cs, mood: .shades, pose: p > 0.14 ? .buttonPress : .relaxed)
            speech(p < 0.16 ? "Nuclear option." : "LAUNCHING!!",
                   from: feet.offset(facing * 8 * cs, 118 * cs), dx: facing * 56,
                   size: p < 0.16 ? 14.5 : 16, accent: p < 0.16 ? ink : red, urgent: p >= 0.16)
            return
        }

        // 0.28–0.50: Giant glowing orbital laser beam + descending cartoon meteor slamming Codex!
        let impactAt: CGFloat = 0.46
        let age = (p - impactAt) / (1 - impactAt)
        let shakeAmp: CGFloat = (age >= 0 && age < 0.55) ? 16.0 * (1 - smooth(age / 0.55)) : (p < impactAt ? 4.0 * ((p - 0.28) / 0.18) : 0)
        let sx = shakeAmp * sin(p * 320)
        let sy = shakeAmp * 0.8 * cos(p * 370)

        local(pt(sx, sy)) {
            if p < impactAt {
                let fallT = (p - 0.28) / (impactAt - 0.28)
                // Warning laser sightline
                let beamW = 6 + 24 * fallT
                fill(box(target.x - beamW / 2, target.y, beamW, bounds.height - target.y, 0),
                     color(0xFF4B2B, 0.22 + 0.35 * fallT))
                fill(box(target.x - beamW * 0.22, target.y, beamW * 0.44, bounds.height - target.y, 0),
                     color(0xFFF3B0, 0.45 + 0.40 * fallT))
                // Huge flaming cartoon meteor plummeting straight onto target
                let mY = bounds.height + 90 - (bounds.height + 90 - target.y) * (fallT * fallT)
                let mPos = pt(target.x, mY)
                glow(mPos, 95 * scale, [color(0xFFE066, 0.90), color(0xFF6B1A, 0.65), color(0xD92B2B, 0)])
                fill(ellipse(mPos, 46 * scale, 42 * scale), color(0x524844), border: 2.6)
                fill(ellipse(mPos.offset(-14 * scale, 8 * scale), 10 * scale, 8 * scale), color(0x3B3330))
                fill(ellipse(mPos.offset(12 * scale, -10 * scale), 13 * scale, 10 * scale), color(0x3B3330))
                fill(ellipse(mPos.offset(8 * scale, 14 * scale), 7 * scale, 6 * scale), color(0x3B3330))
                drawRedButton(at: btnPos, pressed: 1)
                drawCowboy(at: feet, direction: facing, scale: cs, mood: .shades, pose: .relaxed)
            } else {
                // Full-screen white-gold detonation flash
                if age < 0.18 {
                    let f = (1 - smooth(age / 0.18)) * 0.42
                    c.setFillColor(color(0xFFF5D4, f))
                    c.fill(bounds.insetBy(dx: -20, dy: -20))
                }
                let fadeOut = 1 - smooth((age - 0.76) / 0.24)
                fade(fadeOut) {
                    glass(growth: min(1, age * 5.0), at: target)
                    // Triple shockwave rings
                    for (off, mult) in [(0.0 as CGFloat, 1.0 as CGFloat), (0.09, 0.78), (0.18, 0.56)] {
                        let w = limit((age - off) / 0.62)
                        if w > 0 {
                            let r = 40 + (1 - pow(1 - w, 2)) * bounds.width * 0.85 * mult
                            stroke(ellipse(target, r, r), color(0xFF9C36, 0.65 * (1 - w)), 4.0)
                        }
                    }
                    // Iconic flat-vector mushroom cloud rising from target!
                    let rise = smooth(min(1, age * 2.2))
                    let stemH = 190 * scale * rise
                    let stemW = (44 + 18 * rise) * scale
                    let cloudTop = target.offset(0, stemH)
                    fill(box(target.x - stemW / 2, target.y - 10, stemW, stemH, 16 * scale), color(0x464952, 0.78))
                    fill(ellipse(target.offset(0, 14 * scale), 92 * scale * rise, 30 * scale * rise), color(0x525660, 0.72))
                    fill(ellipse(cloudTop, 138 * scale * rise, 68 * scale * rise), color(0xE83B2E, 0.76))
                    fill(ellipse(cloudTop.offset(-54 * scale * rise, -12 * scale), 76 * scale * rise, 52 * scale * rise), color(0xFF7B1A, 0.80))
                    fill(ellipse(cloudTop.offset(54 * scale * rise, -12 * scale), 76 * scale * rise, 52 * scale * rise), color(0xFF7B1A, 0.80))
                    fill(ellipse(cloudTop.offset(0, 12 * scale * rise), 86 * scale * rise, 44 * scale * rise), color(0xFFD94A, 0.86))
                    // Condensation ring around stem
                    stroke(ellipse(target.offset(0, stemH * 0.52), 78 * scale * rise, 16 * scale * rise), color(0xF5F6FA, 0.68), 5.0 * scale)
                }

                drawCowboy(at: feet, direction: facing, scale: cs, mood: .shades, pose: .relaxed)
                if age < 0.78 {
                    let size = min(30, bounds.width / 23)
                    comic("WORLD DESTROYED!!", pt(bounds.midX, bounds.height * 0.76), size, color(0xFF4C33), tilt: -0.02)
                }
                if age > 0.22 {
                    fade(fadeOut) {
                        speech("Cool guys don't look.", from: feet.offset(facing * 10 * cs, 118 * cs), dx: facing * 64, size: 13.5)
                    }
                }
            }
        }
    }

    private func drawRedButton(at ground: CGPoint, pressed: CGFloat) {
        fill(box(ground.x - 16, ground.y, 32, 34, 4), color(0x58606E), border: 2.0)
        fill(box(ground.x - 20, ground.y + 30, 40, 8, 3), color(0x3B414D), border: 1.8)
        let domeH: CGFloat = 12 - 6 * pressed
        fill(box(ground.x - 12, ground.y + 38, 24, domeH, 5), red, border: 1.8)
    }

    // MARK: - Bonus Scene 5: Jurassic Whip (From Reel Menu 00:10.6!)

    func jurassicWhip(_ p: CGFloat) {
        let scale = min(1.08, max(0.72, bounds.width / 760))
        let ground = min(max(24, feet.y - 12), bounds.height - 260 * scale)
        // T-Rex charges across the terminal from right to left (or left to right) with Cowboy riding on its back!
        let dir: CGFloat = facing
        let margin: CGFloat = 240 * scale
        let startX = dir < 0 ? bounds.width + margin : -margin
        let endX = dir < 0 ? -margin : bounds.width + margin
        let rexX = startX + (endX - startX) * p
        let stompFreq: CGFloat = 24
        let strideVal = sin(p * stompFreq)
        let bounce = abs(strideVal) * 14 * scale
        // Heavy footstep screen shake whenever a foot hits the floor!
        let impact = max(0, 1 - abs(strideVal) * 4.5)
        let shakeY = impact * 6.5 * sin(p * 260)

        let cycle = (p * 5).truncatingRemainder(dividingBy: 1)
        let wind = smooth(cycle / 0.42) * (1 - smooth((cycle - 0.82) / 0.18))
        let snap = smooth((cycle - 0.42) / 0.18) * wind
        let whipHit = pt(rexX + dir * 185 * scale, ground + 86 * scale)

        local(pt(0, shakeY)) {
            // Whip lashed from Cowboy on T-Rex's back
            let riderHand = pt(rexX - dir * 10 * scale, ground + bounce + 165 * scale)
            lash(riderHand, to: whipHit, wind: wind, snap: snap, scale: scale * 1.15)

            shadow(pt(rexX, ground), width: 220 * scale)
            local(pt(rexX, ground + bounce), scale: scale, mirror: dir) {
                drawFlatTRex(phase: p * stompFreq, roar: sin(p * 14) > -0.2)

                // Cowboy riding on T-Rex's back!
                let hip = pt(-12, 118)
                let shoulder = pt(-10 + 6 * snap, 154)
                let head = shoulder.offset(0, 17)
                let rider = path([pt(-8, 86), pt(-4, 102), hip, shoulder, head])
                rider.move(to: pt(24, 134))
                rider.addLine(to: shoulder)
                rider.addLine(to: pt(-10 + 18 * snap, 164))
                body(rider, 3.2)
                face(head, .shouting, .cowboy)
            }

            burst(whipHit, (cycle - 0.58) / 0.36, scale: 0.95 * scale)

            if p > 0.18 && p < 0.78 {
                comic("ROAAAR!!", pt(rexX + dir * 115 * scale, ground + bounce + 185 * scale), 22 * scale, color(0x63D452), tilt: -dir * 0.08)
                speech("FASTER, CODEX!!", from: pt(rexX - dir * 10 * scale, ground + bounce + 195 * scale),
                       dx: -dir * 38 * scale, size: 14.5 * scale, accent: red, urgent: true)
            }
        }
    }

    private func drawFlatTRex(phase: CGFloat, roar: Bool) {
        let green = color(0x4E8E3E)
        let belly = color(0x9BC76B)
        let darkGreen = color(0x2F5E24)

        // Back leg + front leg (stomping!)
        for (i, lx) in [-18.0 as CGFloat, 14.0 as CGFloat].enumerated() {
            let s = sin(phase + (i == 0 ? 0 : .pi))
            let footX = lx + s * 22
            let footY = max(0, s * 16)
            let leg = path([pt(lx, 74), pt(lx + s * 10 + 10, 38), pt(footX, footY + 6)])
            stroke(leg, ink, 22)
            stroke(leg, i == 0 ? darkGreen : green, 16)
            fill(box(footX - 6, footY, 26, 9, 4), i == 0 ? darkGreen : green, border: 2.0)
        }

        // Massive tapering tail + plump cartoon T-Rex body
        let bodyShape = CGMutablePath()
        bodyShape.move(to: pt(-155, 76))
        bodyShape.addQuadCurve(to: pt(-52, 114), control: pt(-95, 108))
        bodyShape.addQuadCurve(to: pt(48, 128), control: pt(2, 128))
        bodyShape.addQuadCurve(to: pt(52, 68), control: pt(66, 95))
        bodyShape.addQuadCurve(to: pt(-36, 56), control: pt(8, 46))
        bodyShape.addQuadCurve(to: pt(-155, 76), control: pt(-92, 62))
        bodyShape.closeSubpath()
        fill(bodyShape, green, border: 2.3)

        // Pale green belly patch
        fill(ellipse(pt(6, 70), 34, 14), belly)

        // Hilarious tiny T-Rex arm!
        let tinyArm = path([pt(42, 92), pt(64, 86), pt(70, 79)])
        stroke(tinyArm, ink, 7.5)
        stroke(tinyArm, green, 4.2)

        // Big blocky roaring T-Rex head + chomping jaw + white triangle teeth
        let jawOpen: CGFloat = roar ? 16 : 4
        let upperJaw = path([pt(30, 122), pt(48, 166), pt(122, 160), pt(120, 132), pt(58, 128)])
        upperJaw.closeSubpath()
        fill(upperJaw, green, border: 2.3)

        let lowerJaw = path([pt(50, 126), pt(114, 124 - jawOpen), pt(108, 108 - jawOpen), pt(42, 112)])
        lowerJaw.closeSubpath()
        fill(lowerJaw, green, border: 2.3)

        // Sharp cartoon white teeth
        for tx in stride(from: 74 as CGFloat, through: 112, by: 12) {
            let tooth = path([pt(tx, 132), pt(tx + 5, 122), pt(tx + 10, 132)])
            tooth.closeSubpath()
            fill(tooth, cream, border: 1.2)
        }

        // Angry yellow dino eye + nostril
        fill(ellipse(pt(68, 151), 6.5, 6.5), gold, border: 1.8)
        fill(ellipse(pt(70, 151), 2.4, 4.2), ink)
        stroke(path([pt(60, 159), pt(76, 155)]), ink, 2.2)
        fill(ellipse(pt(108, 150), 2.2, 2.2), ink)
    }
}
