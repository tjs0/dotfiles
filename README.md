```
sudo apt install tmux vim fzf ripgrep git gh
gh auth login

mkdir ~/code
cd ~/code
gh repo clone tjs0/dotfiles
cd ~

ln -s ~/code/dotfiles/.sp .sp
ln -s ~/code/dotfiles/.vimrc .vimrc
ln -s ~/code/dotfiles/.tmux.conf .tmux.conf
ln -s ~/code/dotfiles/.gitconfig .gitconfig
./code/tmux_plugin_setup.sh
./code/vim_plugin_setup.sh
```

Add to end of .bashrc
```
source ~/.sp
```
