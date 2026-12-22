mod arena;
mod combat;
mod items;
mod legacy;
mod protocol;
mod simulation;
mod terrain;
mod wire;

fn main() -> std::io::Result<()> {
    if std::env::var("GAME_PROTOCOL").as_deref() == Ok("1") {
        legacy::run()
    } else {
        wire::run()
    }
}
#[cfg(test)]
mod tests;
