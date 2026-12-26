///|
/// Native entry point.
async fn main {
  let backend = @native.host()
  @host.install(backend)
  let code = @cli.run() catch { _ => 2 }
  (backend.exit)(code)
}
