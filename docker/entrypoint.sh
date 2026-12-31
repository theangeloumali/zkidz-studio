#!/bin/sh
# Created by The Angelo Umali.
# Links the volume's tools and setup models to the image's pinned copies, then starts the server.
set -eu
IMAGE_STORE=/opt/zks
mkdir -p "$ZKS_HOME/models"
# The image owns the tools, so a rebuild with a new tools.lock.json repoints the link.
# A real directory is a bind-mounted host ZKS_HOME holding its own downloads: never delete it.
if [ -L "$ZKS_HOME/tools" ] || [ ! -e "$ZKS_HOME/tools" ]; then
  ln -sfn "$IMAGE_STORE/tools" "$ZKS_HOME/tools"
else
  echo "$ZKS_HOME/tools is a real directory; mount the zks-home volume at $ZKS_HOME instead of a host ZKS_HOME" >&2
  exit 1
fi
# Models fetched later stay in the volume; only the setup models come from the image.
for model in "$IMAGE_STORE"/models/*; do
  [ -e "$model" ] || continue
  target="$ZKS_HOME/models/${model##*/}"
  [ -e "$target" ] || ln -sfn "$model" "$target"
done
# The server and the demo run uv by name; a host gets it on PATH from setup, the image from here.
for uv_dir in "$IMAGE_STORE"/tools/uv/*/; do
  if [ -d "$uv_dir" ]; then PATH="${uv_dir%/}:$PATH"; fi
done
export PATH
exec 9>"$ZKS_HOME/container.lock"
if ! flock --nonblock 9; then
  echo "Another container is using $ZKS_HOME; stop it first" >&2
  exit 1
fi
rm -f "$ZKS_HOME/db/.lock"
exec node /app/apps/server/src/main.ts "$@"
