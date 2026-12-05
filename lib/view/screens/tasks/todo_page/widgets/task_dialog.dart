import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../../core/extensions/theme_extensions.dart';
import '../../../../../core/result.dart';
import '../../../../../core/theme/palette.dart';
import '../../../../../core/ui/feedback_toast.dart';
import '../../../../../core/utils/date_time_utils.dart';
import '../../../../../core/utils/task_labels.dart';
import '../../../../../models/clock_time.dart';
import '../../../../../models/task_tree.dart';
import '../../../../../models/todo_item.dart';
import '../../../../../view_model/tasks_view_model.dart';
import '../../../../widgets/check_circle.dart';
import '../../../../widgets/form_dialog.dart';
import '../../../../widgets/profile_button.dart';
import '../../../../widgets/settings_group.dart';
import 'month_day_dialog.dart';
import 'repeat_end_dialog.dart';
import 'weekday_picker.dart';

/// What the reminder's segmented control offers: no reminder, one, or one
/// each time the task comes round.
enum _ReminderChoice { off, once, repeat }

/// Adds a task, or edits [task] when there is one: its title and
/// description, then the task it's a subtask of, its date, time and reminder
/// in rows like the profile page's settings. A repeating reminder has rows
/// of its own under it: every day, on days of the week, or on a day of the
/// month, and until when.
class TaskDialog extends StatefulWidget {
  const TaskDialog({super.key, this.task, this.parent})
    : assert(task == null || parent == null);

  /// The task to edit, or null for a new one.
  final TodoItem? task;

  /// The task a new one is to be a subtask of, to start with.
  final TodoItem? parent;

  @override
  State<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<TaskDialog> {
  late final TaskDraft _draft;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    final tasks = context.read<TasksViewModel>();
    final parent = widget.parent;
    _draft = parent == null
        ? tasks.draft(widget.task)
        : tasks.subtaskDraft(parent);
    _titleController = TextEditingController(text: _draft.title);
    _descriptionController = TextEditingController(text: _draft.description);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = _draft.now;
    final today = DateUtils.dateOnly(now);
    final date = _draft.day;
    final picked = await showDatePicker(
      context: context,
      // An overdue date is before the first one on offer, so it isn't kept.
      initialDate: date == null || date.isBefore(today) ? null : date,
      firstDate: today,
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) _draft.setDay(picked);
  }

  Future<void> _pickTime() async {
    final time = _draft.time;
    final picked = await showTimePicker(
      context: context,
      initialTime: time == null
          ? TimeOfDay.fromDateTime(_draft.now)
          : TimeOfDay(hour: time.hour, minute: time.minute),
    );
    if (picked != null) _draft.setTime(ClockTime(picked.hour, picked.minute));
  }

  /// Has the user pick the day of the month a monthly task comes round on.
  Future<void> _pickMonthDay() async {
    final picked = await showFormDialog<int>(
      context,
      MonthDayDialog(day: _draft.monthDay ?? 1),
    );
    if (picked != null) _draft.setMonthDay(picked);
  }

  /// Has the user pick how long the task keeps repeating.
  Future<void> _pickEnd() async {
    final picked = await showFormDialog<({DateTime? until})>(
      context,
      RepeatEndDialog(draft: _draft),
    );
    if (picked != null) _draft.setUntil(picked.until);
  }

  /// Has the user pick the task this one is a subtask of, or none.
  Future<void> _pickParent() async {
    final picked = await showFormDialog<_Place>(
      context,
      _ParentDialog(places: _draft.places, parent: _draft.parent),
    );
    if (picked != null) _draft.setParent(picked.task);
  }

  /// Whether the task's being saved, which the form waits for: it stays
  /// open, with what was written in it, should the task not be saved.
  bool _saving = false;

  Future<void> _save() async {
    // As the form is now, which a new day can change since it was drawn: a
    // task that was to repeat from today until today can't come round once
    // tomorrow has begun. Then the form says so, rather than closing with
    // nothing saved.
    if (!_draft.canSave) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    final result = await context.read<TasksViewModel>().save(_draft);
    if (mounted) {
      if (result is Unsaved) {
        setState(() => _saving = false);
      } else {
        Navigator.of(context).pop();
      }
    }
    FeedbackToast.show(result);
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.wB;
    final adding = _draft.adding;
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, child) {
        final date = _draft.day;
        final now = _draft.now;
        final parent = _draft.parent;
        return FormDialog(
          icon: adding ? Icons.add_task_rounded : Icons.edit_rounded,
          title: !adding
              ? "Edit Task"
              : parent == null
              ? "New Task"
              : "New Subtask",
          subtitle: !adding
              ? "Change its details, then save."
              : parent == null
              ? "What do you need to get done?"
              : "What does it take to get that done?",
          content: [
            TextField(
              controller: _titleController,
              onChanged: _draft.setTitle,
              // Ready to type straight away when adding.
              autofocus: adding,
              maxLines: 1,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              cursorColor: AppPalette.accent,
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.2,
              ),
              decoration: formFieldDecoration(context, hint: "Title"),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descriptionController,
              onChanged: _draft.setDescription,
              minLines: 2,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              cursorColor: AppPalette.accent,
              style: TextStyle(color: ink, fontSize: 16, height: 1.35),
              decoration: formFieldDecoration(context, hint: "Description"),
            ),
            const SizedBox(height: 16),
            // The rows' icons are in iOS's system colours, as on the profile
            // page's settings: red for the date and blue for the time, as in
            // Reminders, orange for the alert, indigo for the task it's in,
            // green for how it repeats, and purple for until when.
            FormDialogGroup(
              children: [
                // Only with another task for it to be in.
                if (_draft.places.isNotEmpty)
                  SettingsTile(
                    icon: Icons.account_tree_rounded,
                    color: SystemColors.indigo,
                    title: "Part Of",
                    trailing: _PickedValue(
                      label: parent?.title,
                      onClear: () => _draft.setParent(null),
                    ),
                    onTap: _pickParent,
                  ),
                if (_draft.hasDay)
                  SettingsTile(
                    icon: Icons.calendar_today_rounded,
                    color: SystemColors.red,
                    title: "Date",
                    trailing: _PickedValue(
                      label: date == null
                          ? null
                          : DateTimeUtils.friendlyDay(date, now),
                      onClear: () => _draft.setDay(null),
                    ),
                    onTap: _pickDate,
                  ),
                SettingsTile(
                  icon: Icons.schedule_rounded,
                  color: SystemColors.blue,
                  title: "Time",
                  trailing: _PickedValue(
                    label: _draft.time?.label,
                    onClear: () => _draft.setTime(null),
                  ),
                  onTap: _pickTime,
                ),
                SettingsTile(
                  icon: Icons.notifications_rounded,
                  color: SystemColors.orange,
                  title: "Reminder",
                  subtitle: _ReminderHint(draft: _draft, now: now),
                  bottom: CupertinoSlidingSegmentedControl<_ReminderChoice>(
                    groupValue: switch (_draft.reminder) {
                      Reminder.none => _ReminderChoice.off,
                      Reminder.once => _ReminderChoice.once,
                      _ => _ReminderChoice.repeat,
                    },
                    onValueChanged: (choice) {
                      switch (choice) {
                        case _ReminderChoice.off:
                          _draft.setReminder(Reminder.none);
                        case _ReminderChoice.once:
                          _draft.setReminder(Reminder.once);
                        case _ReminderChoice.repeat:
                          _draft.setRepeating();
                        case null:
                          break;
                      }
                    },
                    children: const {
                      _ReminderChoice.off: FormSegment("Off"),
                      _ReminderChoice.once: FormSegment("Once"),
                      _ReminderChoice.repeat: FormSegment("Repeat"),
                    },
                  ),
                ),
                if (_draft.repeats) ...[
                  SettingsTile(
                    icon: Icons.repeat_rounded,
                    color: SystemColors.green,
                    title: "Repeat",
                    bottom: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: CupertinoSlidingSegmentedControl<Reminder>(
                            groupValue: _draft.reminder,
                            onValueChanged: (reminder) {
                              if (reminder != null) {
                                _draft.setReminder(reminder);
                              }
                            },
                            children: const {
                              Reminder.daily: FormSegment("Daily"),
                              Reminder.weekly: FormSegment("Weekly"),
                              Reminder.monthly: FormSegment("Monthly"),
                            },
                          ),
                        ),
                        if (_draft.reminder == Reminder.weekly) ...[
                          const SizedBox(height: 14),
                          WeekdayPicker(
                            selected: _draft.weekdays,
                            onToggle: _draft.toggleWeekday,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_draft.monthDay case final monthDay?
                      when _draft.reminder == Reminder.monthly)
                    SettingsTile(
                      icon: Icons.event_rounded,
                      color: SystemColors.red,
                      title: "Day of the Month",
                      trailing: DisclosureValue(
                        DateTimeUtils.ordinal(monthDay),
                      ),
                      onTap: _pickMonthDay,
                    ),
                  SettingsTile(
                    icon: Icons.hourglass_bottom_rounded,
                    color: SystemColors.purple,
                    title: "Ends",
                    trailing: _PickedValue(
                      label: _draft.until == null
                          ? null
                          : DateTimeUtils.friendlyDay(_draft.until!, now),
                      none: "Never",
                      onClear: () => _draft.setUntil(null),
                    ),
                    onTap: _pickEnd,
                  ),
                ],
              ],
            ),
          ],
          actions: [
            ProfileButton(
              label: "Cancel",
              tinted: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
            // Only once the task can be saved: with a title, and, for one
            // that's to repeat, with a reminder it can repeat by, whose hint
            // says what it still needs otherwise.
            ProfileButton(
              label: adding ? "Add" : "Save",
              onPressed: _draft.canSave && !_saving ? _save : null,
            ),
          ],
        );
      },
    );
  }
}

/// A row's chosen value, in the accent, with a button that clears it, or
/// [none] before there is one.
class _PickedValue extends StatelessWidget {
  const _PickedValue({
    required this.label,
    this.none = "None",
    required this.onClear,
  });

  final String? label;
  final String none;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (label == null) return DisclosureValue(none);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // A long one, like a task's title, is cut short.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 132),
          child: Text(
            label!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.colors.moreLess,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          onPressed: onClear,
          tooltip: "Clear",
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.cancel_rounded,
            size: 20,
            color: context.colors.wB.withValues(alpha: 0.3),
          ),
        ),
      ],
    );
  }
}

/// What the reminder will do, or what it still needs before it can.
class _ReminderHint extends StatelessWidget {
  const _ReminderHint({required this.draft, required this.now});

  final TaskDraft draft;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final (hint, missing) = switch (draft.reminderStatus()) {
      ReminderStatus.off => ("No reminder", false),
      ReminderStatus.needsDayAndTime => ("Needs a date and a time", true),
      ReminderStatus.needsTime => ("Needs a time", true),
      ReminderStatus.inPast => ("Needs a date and time in the future", true),
      ReminderStatus.endsTooSoon => ("Ends before it comes round", true),
      ReminderStatus.ended => (
        "Ended ${DateTimeUtils.dayInSentence(draft.until!, now)}",
        false,
      ),
      ReminderStatus.ready => switch (draft.rule) {
        final rule? => (repeatSentence(rule, draft.time!, now), false),
        null => (
          "${DateTimeUtils.friendlyDay(draft.day!, now)} at "
              "${draft.time!.label}",
          false,
        ),
      },
    };
    return Text(
      hint,
      style: missing ? TextStyle(color: context.colors.warning) : null,
    );
  }
}

/// What the user picked for the task a task is a subtask of: [task], or
/// none at all, for a task of its own.
class _Place {
  const _Place(this.task);

  final TodoItem? task;
}

/// Has the user pick the task a task is a subtask of, from [places], each
/// under the task it's in itself, or none, for a task of its own. The one
/// it's in now, [parent], is ticked.
class _ParentDialog extends StatelessWidget {
  const _ParentDialog({required this.places, required this.parent});

  final List<TaskNode> places;
  final TodoItem? parent;

  @override
  Widget build(BuildContext context) {
    final current = parent;
    return FormDialog(
      icon: Icons.account_tree_rounded,
      title: "Part Of",
      subtitle: "Pick the task this one is a part of.",
      // Its rows scroll by themselves, made fewer on a short screen.
      contentScrolls: true,
      content: [
        ConstrainedBox(
          // About six rows, then they scroll.
          constraints: BoxConstraints(
            maxHeight: MediaQuery.textScalerOf(context).scale(16) * 3 + 250,
          ),
          child: Material(
            color: context.colors.wB.withValues(alpha: 0.06),
            shape: const RoundedSuperellipseBorder(
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: places.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _PlaceRow(
                    title: "None",
                    detail: "A task of its own",
                    picked: current == null,
                    onTap: () => Navigator.of(context).pop(const _Place(null)),
                  );
                }
                final node = places[index - 1];
                return _PlaceRow(
                  title: node.task.title,
                  depth: node.depth,
                  done: node.task.done,
                  picked: current != null && node.task.uuid == current.uuid,
                  onTap: () => Navigator.of(context).pop(_Place(node.task)),
                );
              },
            ),
          ),
        ),
      ],
      actions: [
        ProfileButton(
          label: "Cancel",
          tinted: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// A task to pick, a step in for each task it's inside of, with its check
/// as its card has it, and a tick at the end of the one that's picked.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.title,
    this.detail,
    this.depth,
    this.done = false,
    required this.picked,
    required this.onTap,
  });

  final String title;
  final String? detail;

  /// How many tasks it's inside of, or null for the row that's no task.
  final int? depth;
  final bool done;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.wB;
    final depth = this.depth;
    final detail = this.detail;
    return MergeSemantics(
      child: Semantics(
        selected: picked,
        button: true,
        child: InkWell(
          onTap: onTap,
          splashFactory: NoSplash.splashFactory,
          highlightColor: ink.withValues(alpha: 0.06),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              // Less for each step once they're many, as on the list.
              14 + 16.0 * (depth ?? 0).clamp(0, 6),
              10,
              12,
              10,
            ),
            child: Row(
              children: [
                if (depth == null)
                  Icon(
                    Icons.horizontal_rule_rounded,
                    size: 20,
                    color: ink.withValues(alpha: 0.4),
                  )
                else
                  CheckCircle(doneness: done ? 1 : 0, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink.withValues(alpha: done ? 0.45 : 1),
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (detail != null)
                        Text(
                          detail,
                          style: TextStyle(
                            color: ink.withValues(alpha: 0.5),
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
                if (picked)
                  Icon(
                    Icons.check_rounded,
                    size: 22,
                    color: context.colors.moreLess,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
