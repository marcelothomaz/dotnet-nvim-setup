#!/bin/bash


# create tmp dir for downloads
mkdir tmp

echo "Verifying dotnet installation..."
# Check if dotnet command exists
if ! command -v dotnet &> /dev/null
then
  echo ".NET is not installed."
  # Download dotnet-install
  curl https://dot.net/v1/dotnet-install.sh -o tmp/dotnet-install
  chmod +x tmp/dotnet-install

  echo "Installing dotnet-install"
  sudo /bin/bash <<EOF
  mv tmp/dotnet-install /usr/local/bin
  EOF

  echo $PATH | grep "/usr/local/bin" 2&>1 /dev/null
  if [ $? -ne 0 ]
  then
    echo "Ensure you add /usr/local/bin to you PATH"
    exit 1
  fi

  /usr/local/bin/dotnet-install -c 9.0
else
  # Get the highest installed .NET SDK version
  DOTNET_VERSION=$(dotnet --version)

  # Extract the major version number
  MAJOR_VERSION=$(echo "$DOTNET_VERSION" | cut -d'.' -f1)

  # Compare the major version
  if (( MAJOR_VERSION >= 9 ))
  then
      echo "Validation successful: .NET SDK version $DOTNET_VERSION is installed and is 9 or greater."
  else
      echo "Validation failed: .NET SDK version $DOTNET_VERSION is installed, but it is less than 9."
      echo "Installing dotnet"
      /usr/local/bin/dotnet-install -c 9.0
  fi

echo "Installing xclip for clipboard interaction"
sudo /bin/bash <<EOF
apt install xclip
EOF

echo "Validating LunarVim requirements..."

echo -e "Checking nvim..."
if ! command -v nvim &> /dev/null; then
    echo " Neovim is not installed."
    exit 1
fi

# Get the first line of nvim --version output, which contains the version string
nvim_version_string=$(nvim --version | head -n 1)

# Extract the version number (e.g., v0.9.5)
# This uses grep with a regex to find "v" followed by digits and dots
nvim_version=$(echo "$nvim_version_string" | grep -oP 'v\d+\.\d+\.\d+')

# If the previous command failed to extract the full version (e.g., for dev builds),
# try to extract just the major and minor version
if [ -z "$nvim_version" ]; then
    nvim_version=$(echo "$nvim_version_string" | grep -oP 'v\d+\.\d+')
fi

# You can then use this variable for conditional logic
# For example, to check if the version is 0.9 or greater
# Note: 'bc -l' is used for floating-point comparisons
if [ $(echo "$nvim_version" | sed 's/v//' | cut -d'.' -f1,2) >= 0.9 | bc -l ]; then
    echo "Neovim version is 0.9 or greater."
else
    echo "Neovim version is less than 0.9. Please upgrade to Neovim 0.9.0+"
    exit 1
fi

echo "Installing ripgrep..."
sudo /bin/bash <<EOF
apt install ripgrep
EOF

echo "Installing lazygit..."
LAZYGIT_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" | \grep -Po '"tag_name": *"v\K[^"]*')
curl -Lo tmp/lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
tar xf tmp/lazygit.tar.gz tmp/lazygit
sudo /bin/bash <<EOF
install tmp/lazygit -D -t /usr/local/bin/
EOF

echo "Installing LunarVim"
LV_BRANCH='release-1.4/neovim-0.9' bash <(curl -s https://raw.githubusercontent.com/LunarVim/LunarVim/release-1.4/neovim-0.9/utils/installer/install.sh)

echo "Copying config files..."
cp -f src/config.lua ~/.config/lvim/
# copy config file
# check if it is possible to make lvim run mason and lazy to already download files
# check netcoredbg requirements
# install netcoredbg
#

echo "Install netcoredbg..."
pushd tmp
git clone https://github.com/Samsung/netcoredbg.git
cd netcoredbg
mkdir build
cd build

sudo /bin/bash <<EOF
apt install cmake make clang clang++
EOF

CC=clang CXX=clang++ DOTNET_DIR=$HOME/.dotnet CMAKE_INSTALL_PREFIX=$HOME/.netcoredbg

if [ $? -ne 0 ]
then
  echo "Failed to build netcoredbg"
  exit 1
fi

make
if [ $? -ne 0 ]
then
  echo "Failed to make netcoredbg"
  exit 1
fi

echo "Make install netcoredbg..."
sudo /bin/bash <<EOF
make install
EOF



echo "Sync'ing plugins and packages..."
lvim --headless "+Lazy! sync" +qa
lvim --headless -c "MasonInstallAll" -c "quitall"

echo "Cleaning up..."
rm -rf tmp


echo "DONE!"
