import AppKit

extension ReelArt {
    func leather(_ curve: CGPath, width: CGFloat) {
        stroke(curve, ink, width + 2.0)
        stroke(curve, color(0x9D5528), width)
        local(pt(0, width * 0.22)) { stroke(curve, color(0xD89A5B, 0.75), width * 0.28) }
    }

    // Graceful curling whip matching the reel's signature S-loop tail.
    func lash(_ hand: CGPoint, to hit: CGPoint, wind: CGFloat, snap: CGFloat, scale: CGFloat = 1) {
        let sign: CGFloat = hit.x < hand.x ? -1 : 1
        let reach = smooth(snap)
        let space = sign < 0 ? bounds.width - hand.x : hand.x
        let length = scale < 1 ? 72 : min(96, max(32, space - 12))
        let loose = hand.offset(-sign * scale * (10 + wind * (length - 10)), scale * (wind * 30 - 28))
        let tip = loose.toward(hit, reach)
        let high = min(115, abs(hit.x - hand.x) * 0.26) * scale
        let a = hand.offset(-sign * 40 * scale, (wind * 74 - 6) * scale)
        let b = loose.offset(-sign * 22 * scale, (wind * 38 - 26) * scale)
        let arch = high * (0.74 + 0.86 * sin(.pi * reach))
        let tangent = a.toward(hand.toward(tip, 0.31).offset(0, arch), reach)
        let curve = path([hand])
        curve.addCurve(to: tip,
                       control1: tangent,
                       control2: b.toward(hand.toward(tip, 0.74).offset(0, -arch * 0.90), reach))
        leather(curve, width: 2.8 * scale)
        let angle = atan2(tangent.y - hand.y, tangent.x - hand.x)
        let handle = path([hand.polar(angle, -4 * scale), hand.polar(angle, 11 * scale)])
        stroke(handle, ink, 5.6 * scale)
        stroke(handle, color(0xBE763E), 3.1 * scale)
        fill(ellipse(hand, 2.0 * scale, 2.0 * scale), cream)
    }

    // Crisp golden-orange starburst rays (matching reel frames 00:01.0 & 00:12.2).
    func burst(_ center: CGPoint, _ t: CGFloat, scale: CGFloat = 1, mega: Bool = false, label: String = "CRACK!") {
        guard t >= 0 && t < 1 else { return }
        let pop = 0.55 + 0.45 * smooth(t * 7)
        local(center, scale: scale * pop) {
            fade(1 - smooth((t - 0.64) / 0.36)) {
                let rays = mega ? 18 : 14
                for i in 0..<rays {
                    let angle = CGFloat(i) * (.pi * 2 / CGFloat(rays)) + 0.11
                    let inner: CGFloat = (mega ? 16 : 9) + t * 7
                    let outer: CGFloat = CGFloat((mega ? 62 : 28) + (i * 11) % (mega ? 26 : 12)) + t * (mega ? 18 : 8)
                    let streak = path([.zero.polar(angle, inner), .zero.polar(angle, outer)])
                    stroke(streak, i.isMultiple(of: 2) ? orange : gold, mega ? 4.2 : 2.3)
                }
                if mega {
                    glow(.zero, 28, [color(0xFFF6D6, 0.78), color(0xFFD24C, 0.28), color(0xFF9000, 0)])
                } else if !label.isEmpty {
                    comic(label, .zero, 17, red, tilt: 0.08)
                }
            }
        }
    }

    func whip(_ p: CGFloat, _ caption: String) {
        let s = cowboyScale
        let cycle = (p * 2).truncatingRemainder(dividingBy: 1)
        let relax = 1 - smooth((cycle - 0.80) / 0.20)
        let wind = smooth(cycle / 0.42) * relax
        let snap = smooth((cycle - 0.42) / 0.18) * relax
        drawCowboy(at: feet, direction: facing, scale: s, mood: snap > 0.65 ? .shouting : .angry,
                   pose: .lash(wind: wind, snap: snap, hit: target))
        burst(target, (cycle - 0.60) / 0.37)
        speech(caption, from: feet.offset(facing * 12 * s, 115 * s), dx: facing * 64)
    }

    // Matches reel 00:10.8–00:12.8:
    // Golden aura + rising energy sparkles + huge overhead lasso + shaking red "GIGA ...!!!" bubble ->
    // hard impact shake + full-window spiderweb glass shatter + 2 concentric golden shockwaves +
    // "MEGA ULTRA GIGA CRACK!!!" + deadpan "That was for you, Codex!".
    func megaWhip(_ p: CGFloat) {
        let s = cowboyScale
        if p < 0.55 {
            let t = p / 0.55
            let shakeAmt = t > 0.60 ? 2.4 * t : 1.2 * t
            let pivot = feet.offset(shakeAmt * sin(t * 170), shakeAmt * 0.8 * cos(t * 130))
            let center = pivot.offset(0, 58 * s)
            let radius = (88 + 72 * t) * s
            glow(center, radius, [color(0xFFE578, 0.28 + t * 0.32), color(0xFFB830, 0.16 * t), color(0xFF9000, 0)])

            // Floating golden energy dust sparkles rising around Cowboy (reel 00:11.0–00:11.8)
            for k in 0..<18 {
                let seed = CGFloat(k)
                let phase = (t * 2.2 + seed * 0.19).truncatingRemainder(dividingBy: 1)
                let sx = sin(seed * 7.3 + phase * 3.1) * (24 + 44 * t) * s
                let sy = (6 + phase * (118 + 26 * t)) * s
                let alpha = sin(phase * .pi) * (0.45 + 0.50 * t)
                let r = (1.6 + CGFloat(k % 3) * 0.85) * (0.7 + 0.4 * t)
                fill(ellipse(pivot.offset(sx, sy), r, r), color(0xFFE46B, alpha))
            }

            let hand = drawCowboy(at: pivot, direction: facing, scale: s, mood: t < 0.32 ? .angry : .shouting, pose: .spin)
            let hub = pivot.offset(0, 128 * s)
            let angle = t * (16 + 38 * t)
            let rx = (76 + 72 * t) * s
            func rotor(_ a: CGFloat) -> CGPoint { hub.offset(rx * cos(a), 19 * s * sin(a)) }
            for k in 0..<3 {
                let st = angle - CGFloat(k) * 1.9
                let trace = path((0...28).map { rotor(st - CGFloat($0) * 0.07) })
                stroke(trace, color(0xDFAA5B, 0.50 - CGFloat(k) * 0.14), 1.7)
            }
            let sling = path([hand])
            sling.addQuadCurve(to: rotor(angle - 2.6), control: hub.offset(-facing * 36 * s, -6 * s))
            for i in 1...44 { sling.addLine(to: rotor(angle - 2.6 + CGFloat(i) * 2.6 / 44)) }
            leather(sling, width: 3.1 * max(0.85, s))
            fill(ellipse(rotor(angle), 2.8, 2.8), cream)

            let bubbleJitter: CGPoint = t >= 0.64
                ? pt(2.6 * sin(t * 240), 1.8 * cos(t * 290))
                : .zero
            let labelText = t < 0.32 ? "Mega..." : t < 0.64 ? "Ultra ..." : "GIGA ...!!!"
            speech(labelText,
                   from: pivot.offset(facing * 16 * s + bubbleJitter.x, 96 * s + bubbleJitter.y),
                   dx: facing * 82,
                   rise: 0,
                   size: 15 + 4.5 * t,
                   accent: t >= 0.32 ? red : ink,
                   urgent: t >= 0.32)
            return
        }

        let snap = smooth((p - 0.55) / 0.05)
        let age = (p - 0.60) / 0.40
        let recovery = smooth((age - 0.78) / 0.22)
        let whipRetract = smooth((age - 0.16) / 0.14)
        let impactShake: CGFloat = (age >= 0 && age < 0.36) ? 14.0 * (1 - smooth(age / 0.36)) : 0
        let sx = impactShake * sin(age * 270)
        let sy = impactShake * 0.8 * cos(age * 320)

        local(pt(sx, sy)) {
            if age >= 0 && age < 0.13 {
                let flash = (1 - smooth(age / 0.13)) * 0.20
                c.setFillColor(color(0xFFF6DE, flash))
                c.fill(bounds.insetBy(dx: -18, dy: -18))
            }
            if age >= 0 {
                fade(1 - recovery) {
                    glass(growth: min(1, age * 6.0), at: target)
                    // Two giant concentric golden shockwave rings (reel 00:12.0–00:12.4)
                    for (offset, mult) in [(0.0 as CGFloat, 1.0 as CGFloat), (0.12, 0.70)] {
                        let wave = limit((age - offset) / 0.65)
                        if wave > 0 {
                            let r = 30 + (1 - pow(1 - wave, 2)) * min(640, bounds.width * 0.76) * mult
                            stroke(ellipse(target, r, r), color(0xFFD24C, 0.62 * (1 - wave)), 3.2)
                        }
                    }
                }
            }
            if age > 0.26 {
                drawCowboy(at: feet, direction: facing, scale: s, mood: .smirk, pose: .relaxed)
            } else {
                drawCowboy(at: feet, direction: facing, scale: s, mood: age > 0.10 ? .smirk : .shouting,
                           pose: .lash(wind: 1 - whipRetract, snap: snap * (1 - whipRetract), hit: target, power: 1.3))
            }
            burst(target, age / 0.85, scale: 1.48, mega: true)
            if age >= 0 {
                let size = min(31, bounds.width / 22)
                let center = pt(max(target.x + 110, size * 8.2), min(bounds.height - 46, target.y + 106))
                fade(1 - smooth((age - 0.62) / 0.22)) {
                    comic("MEGA ULTRA GIGA CRACK!!!", center, size, color(0xEE4538), tilt: 0.015)
                }
            }
            if age > 0.14 {
                fade(1 - recovery) {
                    speech("That was for you, Codex!", from: feet.offset(facing * 10 * s, 118 * s), dx: facing * 64)
                }
            }
        }
    }

    // Organic full-window spiderweb glass fractures with concentric web cross-cracks (reel 00:12.2–00:12.8).
    func glass(growth: CGFloat, at epicenter: CGPoint) {
        let diagonal = hypot(bounds.width, bounds.height)
        let spokes = 12
        func jitter(_ i: Int, _ j: Int) -> CGFloat { sin(CGFloat(i * 211 + j * 97 + 13) * 9.17) }
        local {
            c.addPath(ellipse(epicenter, diagonal * growth, diagonal * growth))
            c.clip()
            let main = CGMutablePath()
            let branch = CGMutablePath()
            var ringPoints: [[CGPoint]] = [[], [], []]
            let ringRadii: [CGFloat] = [56, 132, 235]

            for i in 0..<spokes {
                var cur = epicenter
                var theta = CGFloat(i) * (.pi * 2 / CGFloat(spokes)) + jitter(i, 0) * 0.20
                main.move(to: cur)
                var distAccum: CGFloat = 0
                var recorded = [false, false, false]
                for j in 1...7 {
                    let step = diagonal * 0.145 * (0.70 + abs(jitter(i, j)) * 0.48)
                    theta += jitter(i + 2, j) * 0.16
                    let next = cur.polar(theta, step)
                    main.addLine(to: next)
                    let prevDist = distAccum
                    distAccum += step
                    for rIdx in 0..<ringRadii.count where !recorded[rIdx] && distAccum >= ringRadii[rIdx] {
                        let frac = limit((ringRadii[rIdx] - prevDist) / max(1, step))
                        ringPoints[rIdx].append(cur.toward(next, frac))
                        recorded[rIdx] = true
                    }
                    if j >= 2 && j <= 4 && (i + j).isMultiple(of: 2) {
                        let forkA = theta + (i.isMultiple(of: 2) ? 0.50 : -0.50)
                        let mid = next.polar(forkA, step * 0.52)
                        branch.move(to: next)
                        branch.addLine(to: mid)
                        branch.addLine(to: mid.polar(forkA + jitter(j, i) * 0.4, step * 0.45))
                    }
                    cur = next
                }
            }
            // Concentric spiderweb cross-cracks around the epicenter
            for (rIdx, pts) in ringPoints.enumerated() where pts.count >= 4 {
                for i in 0..<pts.count {
                    if rIdx == 2 && (i % 3 == 1) { continue }
                    let a = pts[i]
                    let b = pts[(i + 1) % pts.count]
                    let mid = a.toward(b, 0.5).offset(jitter(i, rIdx + 5) * 8, jitter(rIdx + 7, i) * 8)
                    branch.move(to: a)
                    branch.addLine(to: mid)
                    branch.addLine(to: b)
                }
            }
            stroke(main, color(0x000000, 0.52), 2.5)
            stroke(main, color(0xDCE6F2, 0.54), 1.15)
            stroke(branch, color(0x000000, 0.34), 1.6)
            stroke(branch, color(0xD0DCEB, 0.40), 0.90)
        }
    }
}
