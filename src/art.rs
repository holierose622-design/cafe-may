//! Rigid joints use the same top-left coordinates, pivots and timing as Artwork.swift.
use eframe::egui::{
    self, emath::Rot2, pos2, vec2, Color32, Context, Painter, Pos2, Rect, TextureHandle, Vec2,
};
use std::{collections::HashMap, f32::consts::PI};
#[derive(Clone, Copy)]
struct Joint {
    origin: Pos2,
    scale: f32,
    rotation: Rot2,
}
impl Joint {
    fn point(self, x: f32, y: f32) -> Pos2 {
        self.origin + self.rotation * (vec2(x, y) * self.scale)
    }
    fn child(self, x: f32, y: f32, degrees: f32) -> Self {
        Self {
            origin: self.point(x, y),
            rotation: self.rotation * Rot2::from_angle(degrees.to_radians()),
            ..self
        }
    }
}
pub struct Art(HashMap<&'static str, TextureHandle>);
macro_rules! texture {
    ($key:literal) => {
        (
            $key,
            include_bytes!(concat!("../../Assets/Rig/", $key)) as &[u8],
        )
    };
}
impl Art {
    pub fn load(ctx: &Context) -> Self {
        let mut textures = HashMap::new();
        for (key, bytes) in [
            texture!("room.jpg"),
            texture!("right-leg.png"),
            texture!("left-leg.png"),
            texture!("dress-underlay.png"),
            texture!("torso.png"),
            texture!("head.png"),
            texture!("braid.png"),
            texture!("cup-arm.png"),
            texture!("teacup.png"),
            texture!("sleeping-cat.png"),
            texture!("sleeping-tail.png"),
            texture!("brand-cup.png"),
        ] {
            let img = image::load_from_memory(bytes)
                .expect("bundled illustration")
                .to_rgba8();
            textures.insert(
                key,
                ctx.load_texture(
                    key,
                    egui::ColorImage::from_rgba_unmultiplied(
                        [img.width() as usize, img.height() as usize],
                        &img,
                    ),
                    egui::TextureOptions::LINEAR,
                ),
            );
        }
        Self(textures)
    }
    fn draw(&self, p: &Painter, key: &str, j: Joint, x: f32, y: f32) {
        let texture = &self.0[key];
        let Vec2 { x: w, y: h } = texture.size_vec2();
        let mut mesh = egui::Mesh::with_texture(texture.id());
        for (dx, dy, u, v) in [
            (0., 0., 0., 0.),
            (w, 0., 1., 0.),
            (w, h, 1., 1.),
            (0., h, 0., 1.),
        ] {
            mesh.vertices.push(egui::epaint::Vertex {
                pos: j.point(x + dx, y + dy),
                uv: pos2(u, v),
                color: Color32::WHITE,
            });
        }
        mesh.indices.extend([0, 1, 2, 0, 2, 3]);
        p.add(mesh);
    }
    pub fn cup(&self, p: &Painter, r: Rect) {
        p.image(
            self.0["brand-cup.png"].id(),
            r,
            Rect::from_min_max(Pos2::ZERO, pos2(1., 1.)),
            Color32::WHITE,
        );
    }
    pub fn paint(
        &self,
        p: &Painter,
        r: Rect,
        scene: bool,
        t: f32,
        rest: bool,
        jump_age: Option<f32>,
    ) {
        let (w, h) = if scene { (972., 690.) } else { (400., 438.) };
        let scale = if scene {
            (r.width() / w).max(r.height() / h)
        } else {
            (r.width() / w).min(r.height() / h)
        };
        let world = Joint {
            origin: r.center() - vec2(w, h) * scale / 2.,
            scale,
            rotation: Rot2::IDENTITY,
        };
        let p = &p.with_clip_rect(r.intersect(p.clip_rect()));
        let cycle = t % 36.;
        let pulse = |at: f32, a: f32, b: f32, c: f32, d: f32| {
            let ease = |f: f32| (1. - (PI * f.clamp(0., 1.)).cos()) / 2.;
            ease((at - a) / (b - a)) * (1. - ease((at - c) / (d - c)))
        };
        let breath = (1. - (2. * PI * t / 4.8).cos()) / 2.;
        let sip = if scene {
            pulse(t % 8., 1., 3., 4., 6.5)
        } else {
            pulse(cycle, 3., 5.8, 7.1, 10.)
        };
        let spill = if scene {
            0.
        } else {
            pulse(cycle, 19., 20.5, 21.2, 25.)
        };
        let reach = if scene {
            0.
        } else {
            pulse(cycle, 20.8, 22.8, 23.3, 26.)
        };
        let sleep = if rest {
            pulse(cycle, 26., 29., 31., 35.)
        } else {
            0.
        };
        let stretch = if rest {
            pulse(cycle, 11., 13.5, 14., 17.)
        } else {
            0.
        };
        let hop = jump_age.map_or(0., |t| pulse(t, 0., 0.55, 0.65, 1.55));
        if scene {
            self.draw(p, "room.jpg", world, 0., 0.)
        }
        let (cx, cy) = if scene { (603., 407.) } else { (193., 261.) };
        let body = world.child(
            cx,
            cy - 1.7 * breath - 12. * hop,
            0.8 * breath + 5. * reach - 1.5 * sip,
        );
        self.draw(p, "dress-underlay.png", body, -40., -81.);
        self.draw(
            p,
            "right-leg.png",
            body.child(-37., 5., 2. * breath + 8. * stretch),
            -18.,
            -11.,
        );
        self.draw(
            p,
            "left-leg.png",
            body.child(-16., 5., -2. * breath - 6. * stretch),
            -12.,
            -10.,
        );
        self.draw(p, "torso.png", body, -46., -67.);
        let head = body.child(13., -58., 3. * sip + 6. * reach + 5. * sleep);
        self.draw(p, "head.png", head, -81., -148.);
        self.draw(
            p,
            "braid.png",
            head.child(72., 6., 2. * breath + 2. * sip - 3. * reach),
            -90.,
            -8.,
        );
        let arm = body.child(
            16.,
            -28.,
            17. * sip - 23. * reach - 12. * spill + 12. * stretch,
        );
        self.draw(p, "cup-arm.png", arm, -66., -37.);
        let cup = arm.child(
            -51. - 8. * spill,
            -23. + 36. * spill,
            42. * spill - 5. * sip,
        );
        self.draw(p, "teacup.png", cup, -15., -14.);
        if !scene {
            for i in 0..3 {
                let f =
                    (1. - (PI * ((cycle - 19.7 - i as f32 * 0.17) / 1.4).clamp(0., 1.)).cos()) / 2.;
                let alpha = (255. * (PI * f).sin()) as u8;
                if alpha > 0 {
                    p.circle_filled(
                        cup.point(-10. - i as f32 * 2. - 15. * f, -4. + 38. * f),
                        2. * scale,
                        Color32::from_rgba_unmultiplied(130, 71, 33, alpha),
                    );
                }
            }
        }
        let (x, y, k) = if scene {
            (521., 499., 0.78)
        } else {
            (120., 352., 0.66)
        };
        let cat = Joint {
            scale: scale * k,
            ..world.child(x, y, 0.)
        };
        let tail = 7. * pulse(t % 17., 12., 12.65, 12.8, 13.65)
            - 3. * pulse(t % 17., 13.65, 14.2, 14.3, 15.);
        self.draw(
            p,
            "sleeping-tail.png",
            cat.child(136., 40., tail),
            -136.,
            -40.,
        );
        self.draw(p, "sleeping-cat.png", cat, 0., 0.);
    }
}
