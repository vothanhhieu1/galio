set runtimepath^=~/.vim runtimepath+=~/.vim/after
let &packpath = &runtimepath
" source ~/.vimrc

set encoding=utf-8

inoremap jk <Esc>
nmap <F8> :TagbarToggle<CR>


syntax on
set expandtab ts=2 sw=2 ai
set number
set relativenumber
set exrc
set secure
set clipboard=unnamedplus
noremap <C-y> "*y

call plug#begin('~/.vim/plugged')
  Plug 'junegunn/fzf', { 'dir': '~/.fzf', 'do': './install --all' }
  Plug 'junegunn/fzf.vim'
  Plug 'rking/ag.vim'
  Plug 'preservim/nerdtree', { 'on': 'NERDTreeToggle' }
  Plug 'mxw/vim-jsx'
  Plug 'pangloss/vim-javascript'
  Plug 'preservim/nerdcommenter'
  Plug 'prettier/vim-prettier', { 'do': 'yarn install --frozen-lockfile --production', 'tag': '1.0.0' }
  Plug 'tomasiser/vim-code-dark'
  Plug 'leafgarland/typescript-vim'
  Plug 'peitalin/vim-jsx-typescript'
  Plug 'vim-airline/vim-airline'
  Plug 'vim-airline/vim-airline-themes'
call plug#end()

nnoremap <C-p> :FZF<CR>
map <C-n> :NERDTreeToggle<CR>

let g:typescript_compiler_binary = 'tsc'
let g:typescript_compiler_options = ''
let g:lsc_auto_map = v:true

set background=dark

let g:airline#extensions#tabline#enabled = 1
let g:airline#extensions#tabline#left_sep = ' '
let g:airline#extensions#tabline#left_alt_sep = '|'

imap <c-x><c-l> <plug>(fzf-complete-line)

map <c-l> :BLines<CR>

:tnoremap <A-h> <C-\><C-N><C-w>h
:tnoremap <A-j> <C-\><C-N><C-w>j
:tnoremap <A-k> <C-\><C-N><C-w>k
:tnoremap <A-l> <C-\><C-N><C-w>l
:nnoremap <A-h> <C-w>h
:nnoremap <A-j> <C-w>j
:nnoremap <A-k> <C-w>k
:nnoremap <A-l> <C-w>l

" use <tab> for trigger completion and navigate to the next complete item
function! s:check_back_space() abort
  let col = col('.') - 1
  return !col || getline('.')[col - 1]  =~ '\s'
endfunction

" Enable backspace in visual mode
vnoremap <BS> x
nnoremap <Space>w :w<CR>
nnoremap <Space>q :q<CR>

" Indent selected area and stay in indent mode.
vnoremap < <gv
vnoremap > >gv

" Move line/block up and down.
xnoremap J :move '>+1<CR>gv-gv
xnoremap K :move '<-2<CR>gv-gv
