import AppKit

enum Hat {
    case cowboy, black, top, redCap, blueCap, crown, sombrero, blonde, bandana, helmet
    case hardHat, viking, party, chef
}

enum Mood {
    case calm, smirk, angry, shouting, happy, codex, shades
}

enum Pose {
    case relaxed, radio, cheer(CGFloat), spin, panicRun(CGFloat), buttonPress
    case lash(wind: CGFloat, snap: CGFloat, hit: CGPoint, power: CGFloat = 1)
}

extension ReelArt {
    func body(_ line: CGPath, _ width: CGFloat = 3.1) {
        stroke(line, ink, width + 3.0)
        stroke(line, cream, width)
    }

    // Draw facing +x and mirror the entire pose. Return the real grip in window
    // coordinates so the whip stays attached through leaning, scaling and recoil.
    @discardableResult
    func drawCowboy(at origin: CGPoint, direction: CGFloat = -1, scale: CGFloat = 1,
                    mood: Mood = .calm, pose: Pose = .relaxed, hat: Hat = .cowboy,
                    tap: CGFloat = 0) -> CGPoint {
        var front = pt(16, 37)
        var rear = pt(-11, 41)
        var lean: CGFloat = 1
        var bend: CGFloat = 0
        var coil = true
        var runPhase: CGFloat? = nil
        switch pose {
        case .relaxed: break
        case .radio: front = pt(18, 74)
        case .cheer(let wave):
            rear = pt(-27, 82 + wave)
            front = pt(27, 82 - wave)
        case .spin:
            rear = pt(-16, 98)
            front = pt(16, 40)
            bend = 4
            coil = false
        case .panicRun(let phase):
            runPhase = phase
            lean = 8
            bend = 3 + abs(sin(phase)) * 3
            rear = pt(-22 + sin(phase) * 14, 52 + cos(phase) * 12)
            front = pt(24 - sin(phase) * 14, 52 - cos(phase) * 12)
        case .buttonPress:
            lean = 5
            front = pt(28, 44)
            rear = pt(-12, 42)
        case .lash(let wind, let snap, _, _):
            lean = -7 * wind + 15 * snap
            bend = 4 * wind - 2 * snap
            rear = pt(-11, 41).toward(pt(-36, 84), wind).toward(pt(44, 58), snap)
            rear.y -= 15 * sin(snap * .pi)
            front = pt(16, 37).toward(pt(22, 50), wind).toward(pt(-18, 40), snap)
            coil = false
        }

        let hand = origin.offset(direction * scale * rear.x, scale * rear.y)
        if case let .lash(wind, snap, hit, power) = pose {
            lash(hand, to: hit, wind: wind, snap: snap, scale: scale * power)
        }
        local(origin, scale: scale, mirror: direction) {
            shadow(.zero, width: 66)
            let hip = pt(0, 34 - bend)
            let chest = pt(lean, 66 - bend)
            let head = chest.offset(lean * 0.28, 17)
            let legs: CGMutablePath
            if let ph = runPhase {
                let s = sin(ph)
                let c = cos(ph)
                legs = path([
                    pt(-16 + s * 16, max(0, -c * 11)),
                    pt(-6 + s * 8, 17),
                    hip,
                    pt(8 - s * 8, 17),
                    pt(16 - s * 16, max(0, c * 11))
                ])
            } else {
                legs = path([pt(-17, 0), pt(-9 - bend, 17), hip, pt(11 + bend, 18), pt(18, tap)])
            }
            legs.move(to: hip)
            legs.addLine(to: chest)
            legs.addLine(to: head)
            let elbow = chest.toward(rear, 0.5).offset(-7, -3)
            let other = chest.toward(front, 0.5).offset(5, -2)
            legs.move(to: rear)
            legs.addLine(to: elbow)
            legs.addLine(to: chest)
            legs.addLine(to: mood == .shouting && coil ? pt(28, 58) : other)
            legs.addLine(to: front)
            body(legs)
            if coil { coiledWhip(pt(-12, 34 - bend)) }
            face(head, mood, hat)
            if case .radio = pose { walkie(front) }
        }
        return hand
    }

    func coiledWhip(_ at: CGPoint) {
        local(at, angle: -0.42) {
            let loops = CGMutablePath()
            loops.addEllipse(in: CGRect(x: -9.5, y: -7, width: 19, height: 13.5))
            loops.addEllipse(in: CGRect(x: -6, y: -4, width: 12, height: 7.5))
            loops.move(to: pt(-3, 1))
            loops.addLine(to: pt(6, 11.5))
            stroke(loops, ink, 4.2)
            stroke(loops, color(0xB8733B), 2.0)
            stroke(path([pt(2, 7.5), pt(6, 11.5)]), gold, 2.2)
        }
    }

    func walkie(_ at: CGPoint) {
        local(at, angle: -0.10) {
            let antenna = path([pt(4, 9), pt(6, 28)])
            stroke(antenna, ink, 4)
            stroke(antenna, color(0xA7B9C3), 1.8)
            fill(box(-6.5, -10, 13.5, 21.5, 2.5), color(0x526070), border: 2)
            fill(box(-4.2, 3, 9, 5, 1), color(0x96F0CA), border: 1)
            for i in 0...2 {
                let y = CGFloat(-3 * i)
                stroke(path([pt(-3, y), pt(4, y)]), ink, 1.4)
            }
            fill(box(6.5, 1, 2, 5, 1), orange)
            for i in 0...1 {
                let line = CGMutablePath()
                line.addArc(center: pt(6, 27), radius: CGFloat(6 + i * 5),
                            startAngle: -0.63, endAngle: 0.63, clockwise: false)
                stroke(line, gold, 1.6)
            }
        }
    }

    func face(_ at: CGPoint, _ mood: Mood, _ hat: Hat) {
        local(at) {
            let radius: CGFloat = mood == .codex ? 17.5 : 14.5
            fill(ellipse(.zero, radius, radius), cream, border: 2.5)
            if mood == .codex {
                blossom()
            } else if mood == .shades {
                // Cool dark aviator shades for Ultimate World Destroyer
                fill(box(-5.5, -1.5, 8.2, 5.2, 1.4), ink)
                fill(box(3.5, -1.5, 8.2, 5.2, 1.4), ink)
                stroke(path([pt(-8, 2.2), pt(12.2, 2.2)]), ink, 1.8)
                stroke(path([pt(-4, 2.4), pt(-1.2, 0.2)]), color(0xFFFFFF, 0.55), 1.1)
                stroke(path([pt(5, 2.4), pt(7.8, 0.2)]), color(0xFFFFFF, 0.55), 1.1)
                let mouth = path([pt(-2, -5.2)])
                mouth.addQuadCurve(to: pt(7.2, -3.2), control: pt(4.2, -9.2))
                stroke(mouth, ink, 1.75)
            } else {
                for side: CGFloat in [-1, 1] {
                    let x = 2.4 + side * 4.8
                    if mood == .happy {
                        let eye = path([pt(x - 2.2, 0)])
                        eye.addQuadCurve(to: pt(x + 2.2, 0), control: pt(x, 5.2))
                        stroke(eye, ink, 1.9)
                    } else {
                        fill(ellipse(pt(x, 0.8), 1.6, 2.2), ink)
                        let slope: CGFloat = mood == .angry || mood == .shouting ? 2.8 : 0.4
                        let rise: CGFloat = mood == .smirk && side == -1 ? 1.8 : 0
                        stroke(path([pt(x - side * 2.8, 4.4 + rise), pt(x + side * 2.4, 4.4 + rise + slope)]), ink, 1.75)
                    }
                }
                let mouth = path([pt(-2, -5.2)])
                switch mood {
                case .shouting, .happy:
                    fill(ellipse(pt(2.2, -6.2), 4.4, 3.6), ink)
                    fill(ellipse(pt(2.2, -7.8), 2.6, 1.2), color(0xF36B62))
                case .smirk:
                    mouth.addQuadCurve(to: pt(7.2, -3.2), control: pt(4.2, -9.2))
                case .calm:
                    mouth.addQuadCurve(to: pt(5.4, -5.2), control: pt(2.2, -7.4))
                case .angry:
                    mouth.addQuadCurve(to: pt(6.2, -6.4), control: pt(2.2, -4.0))
                case .codex, .shades: break
                }
                stroke(mouth, ink, 1.75)
            }
            headwear(hat, radius: radius)
        }
    }

    // Authentic 6-lobe OpenAI/Codex blossom knot logo.
    func blossom() {
        local(pt(0, -0.7), scale: 1.18) {
            for i in 0..<6 {
                local(angle: CGFloat(i) * .pi / 3) {
                    let loop = CGMutablePath()
                    loop.addArc(center: pt(-1.27, 5.95), radius: 5.25,
                                startAngle: 0.63, endAngle: .pi, clockwise: false)
                    loop.addLine(to: pt(-6.52, 0.30))
                    loop.addLine(to: pt(0, -3.46))
                    stroke(loop, ink, 1.72)
                }
            }
        }
    }

    // Iconic clean flat cowboy hat (matching reel's unmistakable silhouette!)
    func headwear(_ hat: Hat, radius: CGFloat = 14.5) {
        let baseY = radius - 3.5
        switch hat {
        case .cowboy:
            let brown = color(0x6D3E22)
            let dark = color(0x3E2110)
            let crown = path([pt(-11, baseY + 1), pt(-9, baseY + 15), pt(9, baseY + 15), pt(11, baseY + 1)])
            crown.closeSubpath()
            fill(crown, brown, border: 2.1)
            fill(box(-10.2, baseY + 2.5, 20.4, 3.4, 0), dark)
            fill(box(-23, baseY - 1.2, 46, 4.6, 2.3), brown, border: 2.1)
        case .black:
            let charcoal = color(0x21242D)
            let band = color(0x5E6472)
            let rim = color(0x8C95A6)
            let crown = path([pt(-11.5, baseY + 1), pt(-9.5, baseY + 15.5), pt(9.5, baseY + 15.5), pt(11.5, baseY + 1)])
            crown.closeSubpath()
            fill(crown, charcoal, border: 1.8, borderColor: rim)
            fill(box(-10.5, baseY + 2.5, 21, 3.4, 0), band)
            fill(box(-24, baseY - 1.2, 48, 4.8, 2.4), charcoal, border: 1.8, borderColor: rim)
        case .top:
            fill(box(-11, baseY, 22, 20, 2), color(0x2A2B36), border: 2, borderColor: color(0x7B8194))
            fill(box(-10, baseY + 3, 20, 4, 0), color(0xC295F0))
            fill(box(-19, baseY - 2, 38, 5, 2), color(0x3D3F4F), border: 2, borderColor: color(0x7B8194))
        case .redCap, .blueCap:
            let paint = color(hat == .redCap ? 0xF03835 : 0x358FF5)
            let cap = CGMutablePath()
            cap.addArc(center: pt(0, baseY), radius: 14.5, startAngle: 0, endAngle: .pi, clockwise: false)
            cap.closeSubpath()
            fill(cap, paint, border: 2)
            fill(ellipse(pt(0, baseY + 14.5), 2.7, 2), paint, border: 1)
            fill(box(1, baseY - 1, 21, 4.2, 2), paint, border: 1.6)
        case .crown:
            let crown = path([pt(-12, baseY), pt(-14, baseY + 16), pt(-6, baseY + 9), pt(0, baseY + 19),
                              pt(6, baseY + 9), pt(14, baseY + 16), pt(12, baseY)])
            crown.closeSubpath()
            fill(crown, gold, border: 2)
            fill(ellipse(pt(0, baseY + 5), 2.5, 2.5), red)
        case .sombrero:
            fill(box(-11, baseY + 2, 22, 14, 6), color(0xDDA45B), border: 2)
            fill(box(-11, baseY + 4, 22, 4, 1), red)
            fill(ellipse(pt(0, baseY + 2), 26, 4.8), color(0xFFDA84), border: 2)
        case .blonde:
            let hair = path([pt(-14, baseY - 7), pt(-17, baseY + 6), pt(-10, baseY + 4), pt(-10, baseY + 15),
                             pt(-4, baseY + 10), pt(5, baseY + 18), pt(5, baseY + 12), pt(14, baseY + 14),
                             pt(11, baseY + 7), pt(16, baseY + 2), pt(7, baseY + 1), pt(2, baseY + 6),
                             pt(-4, baseY), pt(-7, baseY + 4)])
            hair.closeSubpath()
            fill(hair, color(0xFFE686), border: 1.8)
        case .bandana:
            fill(path([pt(-10, baseY + 1), pt(-26, baseY + 8), pt(-22, baseY), pt(-27, baseY - 5), pt(-12, baseY - 2)]), red, border: 1.5)
            fill(box(-14.5, baseY - 1, 29, 7, 3), color(0xEF3333), border: 1.5)
            for i in -1...1 { fill(ellipse(pt(CGFloat(i * 8), baseY + 2), 1.3, 1.3), cream) }
        case .helmet:
            let dome = CGMutablePath()
            dome.addArc(center: pt(0, baseY - 1), radius: 15.5, startAngle: 0, endAngle: .pi, clockwise: false)
            dome.closeSubpath()
            fill(dome, color(0x526B36), border: 2)
            fill(box(-17, baseY - 2, 34, 4, 2), color(0x41562A), border: 1.6)
        case .hardHat:
            // Bright yellow construction hard hat (matching reel 00:07.333!)
            let dome = CGMutablePath()
            dome.addArc(center: pt(0, baseY), radius: 15, startAngle: 0, endAngle: .pi, clockwise: false)
            dome.closeSubpath()
            fill(dome, color(0xF7C931), border: 2)
            fill(box(-4, baseY + 6, 8, 10, 2), color(0xE0AE18), border: 1.4)
            fill(box(-18, baseY - 2, 36, 4.4, 2), color(0xF7C931), border: 1.8)
        case .viking:
            // Steel horned Viking helmet (matching reel 00:07.333!)
            let dome = CGMutablePath()
            dome.addArc(center: pt(0, baseY), radius: 14.5, startAngle: 0, endAngle: .pi, clockwise: false)
            dome.closeSubpath()
            fill(dome, color(0x8E9AA8), border: 2)
            fill(box(-15.5, baseY - 1.5, 31, 4, 1.5), color(0x636E7B), border: 1.5)
            for s: CGFloat in [-1, 1] {
                let horn = CGMutablePath()
                horn.move(to: pt(s * 12, baseY + 5))
                horn.addQuadCurve(to: pt(s * 24, baseY + 21), control: pt(s * 25, baseY + 8))
                horn.addQuadCurve(to: pt(s * 10, baseY + 11), control: pt(s * 18, baseY + 13))
                horn.closeSubpath()
                fill(horn, color(0xF2EAD5), border: 1.6)
            }
        case .party:
            // Festive red-and-white party cone with pom-pom (matching reel 00:07.333!)
            let cone = path([pt(-11, baseY), pt(0, baseY + 24), pt(11, baseY)])
            cone.closeSubpath()
            fill(cone, color(0xEE4540), border: 1.9)
            stroke(path([pt(-7, baseY + 7), pt(7, baseY + 7)]), cream, 2.4)
            stroke(path([pt(-4, baseY + 14), pt(4, baseY + 14)]), gold, 2.2)
            fill(ellipse(pt(0, baseY + 25), 3.6, 3.6), gold, border: 1.4)
        case .chef:
            // Puffy white Chef toque (matching reel 00:07.667!)
            fill(box(-11, baseY, 22, 11, 2), cream, border: 1.8)
            for cx: CGFloat in [-8.5, 0, 8.5] {
                fill(ellipse(pt(cx, baseY + 15 + (cx == 0 ? 3 : 0)), 7.2, 6.8), cream, border: 1.7)
            }
            fill(box(-10, baseY + 2, 20, 9, 1), cream)
        }
    }

    func working(_ elapsed: CGFloat) {
        let s = cowboyScale
        drawCowboy(at: feet, direction: facing, scale: s, mood: elapsed > 8 ? .angry : .calm, tap: abs(sin(elapsed * 5.2)) * 4.5)
        let label = lettering("\(Int(elapsed))s", 11, cream)
        let w = label.size().width
        let y = min(feet.y + 124 * s, bounds.height - 19)
        fill(box(feet.x - w / 2 - 6, y - 2, w + 12, 18, 6), color(0x282B33, 0.94))
        label.draw(at: pt(feet.x - w / 2, y))
    }

    func done(_ p: CGFloat, _ aborted: Bool) {
        let s = cowboyScale
        let out = smooth((p - 0.75) / 0.25)
        fade(1 - out) {
            let jump = abs(sin(p * 3 * .pi)) * 12 * (1 - p)
            let at = feet.offset(0, jump)
            drawCowboy(at: at, direction: facing, scale: s, mood: aborted ? .angry : .happy, pose: .cheer(6 * sin(p * 18)))
            speech(aborted ? "STOPPED" : "DONE!", from: at.offset(0, 120 * s), size: 17,
                   accent: aborted ? red : color(0x178748))
        }
        fade(out) { drawCowboy(at: feet, direction: facing, scale: s) }
    }
}
