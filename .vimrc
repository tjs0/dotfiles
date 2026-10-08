let mapleader = "\<Space>"

" let g:skip_defaults_vim=1
" set mouse=
" set ttymouse=
set background=dark
set viminfo=!,'100,<500,s10,h
set expandtab
set shiftwidth=2
set softtabstop=2
set nostartofline
set noswapfile
set showcmd
set ic
set hls

" clear highlight
nnoremap <CR> :noh<CR>

" repeat last command
nnoremap <Leader>; @:

" splits
set splitbelow
set splitright
map <Leader>sh :sp<CR>
map <Leader>sv :vsp<CR>

" persistant undo
set undodir=~/.vim/undodir
set undofile
" max changes that can be undone
set undolevels=100
" max lines to save for undo on a buffer reload
set undoreload=10000

" remember spot in buffer
if v:version >= 700
  au BufLeave * let b:winview = winsaveview()
  au BufEnter * if(exists('b:winview')) | call winrestview(b:winview) | endif
endif

" Ctrl+r: replace visually selected text
vnoremap <C-r> "hy:%s/<C-r>h//gc<left><left><left>

 " #/*, n/N...searches for visually selected text
vnoremap <silent> * :<C-U>
  \let old_reg=getreg('"')<Bar>let old_regtype=getregtype('"')<CR>
  \gvy/<C-R><C-R>=substitute(
  \escape(@", '/\.*$^~['), '\_s\+', '\\_s\\+', 'g')<CR><CR>
  \gV:call setreg('"', old_reg, old_regtype)<CR>
vnoremap <silent> # :<C-U>
  \let old_reg=getreg('"')<Bar>let old_regtype=getregtype('"')<CR>
  \gvy?<C-R><C-R>=substitute(
  \escape(@", '?\.*$^~['), '\_s\+', '\\_s\\+', 'g')<CR><CR>
  \gV:call setreg('"', old_reg, old_regtype)<CR>

" plugins
" airline
let g:airline#extensions#tabline#enabled = 1

" NERDTree
map <Leader>nt :NERDTreeToggle<CR>
map <Leader>nf :NERDTreeFind<CR>

" CtrlP
" let g:ctrlp_open_multiple_files='i'
" let g:ctrlp_working_path_mode = 'a'
" let g:ctrlp_custom_ignore = '\v[\/](\.git|build|eclipse-bin)$'
" fzf
nnoremap <silent> <C-p> :Files<CR>
