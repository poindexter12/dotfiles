# Login shells only, interactive or not (`zsh -lc CMD`). Machine-local hook in
# the REAL home, so it belongs to the machine and survives switching sets;
# absent on most machines. See the matching hook at the end of .zshrc.
if [[ -r "$HOME/.config/zsh-local/zprofile.zsh" ]]; then
  source "$HOME/.config/zsh-local/zprofile.zsh"
fi
