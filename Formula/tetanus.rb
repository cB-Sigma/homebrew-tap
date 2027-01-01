class Tetanus < Formula
  desc "Use Rust crates from the Blood programming language"
  homepage "https://github.com/cB-Sigma/tetanus"
  url "https://github.com/cB-Sigma/tetanus/archive/bfc6f3838f46a60ef27159f99bba37b62f7ea46e.tar.gz"
  version "0.1.2"
  sha256 "2b6a3c8eb1e304b0d9e71eb1a01aab7a7105524a28ff9e399619239f6f2bdc4b"
  license "MIT"

  livecheck do
    url :stable
    strategy :github_latest
  end

  depends_on "rust" => :build

  on_macos do
    # Blood has no compiler for Intel Macs.
    depends_on arch: :arm64
  end

  on_linux do
    depends_on "lld" => :build
    depends_on "llvm" => :build
  end

  # Half of tetanus is written in Blood. This compiler only builds it and is not installed: it is the version
  # that tetanus was tested with, so a new Blood cannot break this formula. Written by .github/scripts/bump.py.
  resource "blood" do
    on_macos do
      url "https://github.com/anomalyco/blood/releases/download/v0.0.30/blood-0.0.30-macos-arm64.tar.gz"
      sha256 "302e8fa1c7cdf15822870f8c4577eb7fd1f4796f06beedba6f545f2ac55007ed"
    end
    on_linux do
      on_arm do
        url "https://github.com/anomalyco/blood/releases/download/v0.0.30/blood-0.0.30-linux-arm64.tar.gz"
        sha256 "db755c912a1de54152ba1cb7bebcc0cf7266356416df4f29e650df3bae96a387"
      end
      on_intel do
        url "https://github.com/anomalyco/blood/releases/download/v0.0.30/blood-0.0.30-linux-x86_64.tar.gz"
        sha256 "634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab"
      end
    end
  end

  def install
    system "cargo", "build", "--lib", "--release", "--locked", "--package", "tetanus-bridge",
           "--manifest-path", "rust/Cargo.toml"
    (buildpath/"rust/gen/blood/vendor/lib").install "rust/target/release/libtetanus_bridge.a"
    bin.mkpath
    resource("blood").stage do
      blood = Pathname.pwd/"blood"
      # Blood refuses to keep its cache inside the project, which is where Homebrew's HOME is.
      with_env(HOME: Pathname.pwd) do
        cd(buildpath) { system blood, "build", "--release", "-o", bin/"tetanus" }
      end
    end
  end

  def caveats
    <<~EOS
      To have `blood run` install the Rust crates your code uses, run this once:
        tetanus on
      and put the line it prints into your shell's startup file.

      tetanus works with the Blood and Rust you have. If you have none:
        brew install anomalyco/tap/blood rust
    EOS
  end

  test do
    assert_match "tetanus #{version}", shell_output("#{bin}/tetanus version")

    # The wrapper has to keep working after an upgrade deletes this version's folder.
    ENV["TETANUS_HOME"] = testpath/"home"
    system bin/"tetanus", "on"
    assert_match "#{opt_bin}/tetanus", (testpath/"home/bin/blood").read

    # It reads Blood code, and refuses a name that is one slip away from a known crate.
    (testpath/"package.blood").write "Package {\n    name: \"shop\"\n}\n"
    (testpath/"main.blood").write "namespace shop\n\nfn f() needs { tetanus.ammonla } {}\n"
    assert_match "did you mean `tetanus.ammonia`", shell_output("#{bin}/tetanus build 2>&1", 1)
  end
end
