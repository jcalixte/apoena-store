cask "apoena-store" do
  version "0.1.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/jcalixte/apoena-store/releases/download/v#{version}/ApoenaStore-#{version}.zip"
  name "Apoena Store"
  desc "Catalog of the jcalixte tap, with release notes for every skipped version"
  homepage "https://github.com/jcalixte/apoena-store"

  depends_on macos: :sonoma

  # No `uninstall quit:`: the store upgrades itself, and quitting it would kill the brew
  # process doing the upgrade. It offers "Relaunch to finish" instead.
  app "Apoena Store.app"

  zap trash: [
    "~/Library/Caches/dev.apoena.store",
    "~/Library/Preferences/dev.apoena.store.plist",
  ]
end
