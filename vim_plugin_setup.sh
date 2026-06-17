#!/bin/bash

# https://medium.com/@paulodiovani/installing-vim-8-plugins-with-the-native-pack-system-39b71c351fea

mkdir -p ~/.vim/pack/plugins/start
cd ~/.vim/pack
git init
cd plugins/start

git submodule add https://github.com/scrooloose/nerdtree
git submodule add https://github.com/scrooloose/nerdcommenter
git submodule add https://github.com/tpope/vim-sensible
git submodule add https://github.com/tpope/vim-unimpaired
git submodule add https://github.com/tpope/vim-surround
git submodule add https://github.com/tpope/vim-repeat
git submodule add https://github.com/tpope/vim-abolish
git submodule add https://github.com/tpope/vim-fugitive
git submodule add https://github.com/vim-airline/vim-airline
git submodule add https://github.com/christoomey/vim-tmux-navigator
git submodule add https://github.com/rust-lang/rust.vim
# sudo apt install fzf ripgrep
git submodule add https://github.com/junegunn/fzf
git submodule add https://github.com/junegunn/fzf.vim

git commit -m 'initial commit'

# update process
# git submodule update --remote --merge
# git add .
# git commit -m 'updated'
