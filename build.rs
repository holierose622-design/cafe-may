fn main() {
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        println!("cargo:rerun-if-changed=CafeMay.rc");
        println!("cargo:rerun-if-changed=CafeMay.ico");
        embed_resource::compile("CafeMay.rc", embed_resource::NONE)
            .manifest_required()
            .expect("compile Windows application icon and version information");
    }
}
