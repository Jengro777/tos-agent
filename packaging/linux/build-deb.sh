#!/usr/bin/env bash
set -euo pipefail

version="${1:?version is required}"
bundle_dir="${2:?Flutter Linux bundle directory is required}"
output_file="${3:?output .deb path is required}"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
package_root="$(mktemp -d)"
trap 'rm -rf "$package_root"' EXIT

install_dir="$package_root/opt/tospino-agent"
control_dir="$package_root/DEBIAN"
applications_dir="$package_root/usr/share/applications"
icons_dir="$package_root/usr/share/icons/hicolor/512x512/apps"
binary_dir="$package_root/usr/bin"

install -d \
  "$install_dir" \
  "$control_dir" \
  "$applications_dir" \
  "$icons_dir" \
  "$binary_dir"

cp -a "$bundle_dir/." "$install_dir/"
ln -s /opt/tospino-agent/ai_product_publisher "$binary_dir/tospino-agent"
install -m 0644 \
  "$repo_root/packaging/linux/tospino-agent.desktop" \
  "$applications_dir/tospino-agent.desktop"
install -m 0644 \
  "$repo_root/web/icons/Icon-512.png" \
  "$icons_dir/tospino-agent.png"

installed_size="$(du -sk "$package_root/opt" | cut -f1)"
cat > "$control_dir/control" <<EOF
Package: tospino-agent
Version: $version
Section: utils
Priority: optional
Architecture: amd64
Installed-Size: $installed_size
Depends: libc6 (>= 2.35), libgtk-3-0, libstdc++6
Maintainer: Jengro <pm87@topsinop.com>
Description: Tospino Agent product publishing desktop application
 AI-powered desktop workspace for creating, saving, and publishing merchant products.
EOF

mkdir -p "$(dirname "$output_file")"
dpkg-deb --build --root-owner-group "$package_root" "$output_file"
