typeset -gU path PATH
typeset -gU fpath FPATH
typeset -gU manpath MANPATH 2>/dev/null

source "${ZDOTDIR:-$HOME}/.config/zsh/init.zsh"

# Machine-local hook, in the REAL home so it belongs to the machine and
# survives switching sets. Deliberately the very last thing: after every
# conf.d fragment, mise activate included, so whatever it puts on PATH stays
# first. Absent on most machines. A login shell also runs zprofile.zsh, so
# the two must be safe to source twice.
if [[ -r "$HOME/.config/zsh-local/zshrc.zsh" ]]; then
  source "$HOME/.config/zsh-local/zshrc.zsh"
fi
