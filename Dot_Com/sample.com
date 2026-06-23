. /etc/profile
 
 
proc_name="sample_policy"
 
#
#-- Set local environment variable that we are running a batch type job.
#-- Also set local variable to indicate if we are running within Tivoli.
#
 
IN_BATCH_JOB="TRUE"		; export IN_BATCH_JOB
 
if [ "$IN_TIVOLI" = "" ]
then
  in_tivoli="TRUE"
else
  in_tivoli=$IN_TIVOLI
fi
 
#
#-- Determine the current environment based on the current user id. Invoke the
#-- Suntrac login command file based on the current environment.
#
 
. "$HOME"/.batch_profile
. "$HOME"/.batch_dates
 
#
#-- Get current date/time, set log file name, and write first line in log
#-- file.
#
 
log_filnam="$q1_log/$proc_name.$batch_log_date_time"
 
printf "****\n" >$log_filnam
printf "** Start ALZ SEND POLICY processing at $batch_curr_date_time\n" >>$log_filnam
printf "****\n" >>$log_filnam
 
#
#-- Process all bookings in the data repository #3 to load into the
#-- ALZ_BKG_CHANGE table to be processed below.
#
 
printf "****\n" >>$log_filnam
printf "** Process data rep #3 to load potential bkgs into ALZ_BKG_CHANGE\n" >>$log_filnam
printf "****\n" >>$log_filnam
printf "\n" >>$log_filnam
 
$setenv_ $SA_CURR_ENVIR q1
$run_ alz_allianz_load /nodebug
if [ "$ret_stat" != "1" ]
then
printf "*** ALZ_ALLIANZ_BATCH failed, process terminated ***\n" >>$log_filnam
    if [ "$in_tivoli" = "TRUE" ]
    then
      exit 1
    else
      return 1
    fi
else
  printf "...ALZ LOAD was successful...\n" >>$log_filnam
  printf "\n" >>$log_filnam
fi
 
#
#-- Run program to process all bookings that have been added, modified, or
#-- changed with Allianz insurance booked. Send new, modified, or cancelled
#-- policies to Allianz
#
 
printf "****\n" >>$log_filnam
printf "** Run ALZ_SEND_POLICY to send policies to Allianz\n" >>$log_filnam
printf "****\n" >>$log_filnam
printf "\n" >>$log_filnam
 
$run_ alz_send_policy /nodebug
 
if [ "$ret_stat" != "1" ]
then
printf "*** ALZ SEND POLICY failed, process terminated ***\n" >>$log_filnam
    if [ "$in_tivoli" = "TRUE" ]
    then
      exit 1
    else
      return 1
    fi
fi
 
printf "...ALZ SEND POLICY was successful...\n" >>$log_filnam
 
#
#-- exit script
#
 
if [ "$in_tivoli" = "TRUE" ]
then
   exit 0
else
   return 0
fi