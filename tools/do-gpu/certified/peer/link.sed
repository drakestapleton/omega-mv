/^  if not sb_guard$/s/sb_guard/mp_ready/
/^  ret sc_artifact 0 pc_dest false$/s/sc_artifact 0 pc_dest false/mp_gate/
/^remrc = do_run_worker cs st did dlns$/s/do_run_worker/mp_call/
/^ret do_exec_ssh_all part ip 0 ipl dlns$/s/do_exec_ssh_all/mp_send/
/^  ret sc_complete$/s/sc_complete/mp_finish/
/^  do_wstr 1 sc_checked$/d
/^  do_wstr 1 part buf 0 p$/d
/^fn sc_audit /,/^end$/s/^  ret true$/  ret mp_pass buf p/
/^  if or do_is_cmd n cmd dq_cmd or do_is_cmd n cmd pc_plan do_is_cmd n cmd dq_burst$/s/or do_is_cmd n cmd pc_plan //
/do_wstr 2 sc_usage$/s/sc_usage/mp_usage/
