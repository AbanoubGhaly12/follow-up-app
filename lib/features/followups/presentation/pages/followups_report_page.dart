import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import '../bloc/followup_bloc.dart';
import '../bloc/followup_event.dart';
import '../bloc/followup_state.dart';
import '../../data/models/followup_model.dart';
import '../../../../core/widgets/detail_view_sheet.dart';
import '../../../zones/presentation/bloc/zone_bloc.dart';
import '../../../streets/presentation/bloc/street_bloc.dart';
import '../../../streets/presentation/bloc/street_event.dart';
import '../../../streets/presentation/bloc/street_state.dart';

import 'package:printing/printing.dart';
import '../../../../core/services/report_generator.dart';

class FollowupsReportPage extends StatefulWidget {
  const FollowupsReportPage({super.key});

  @override
  State<FollowupsReportPage> createState() => _FollowupsReportPageState();
}

class _FollowupsReportPageState extends State<FollowupsReportPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DateTime? _selectedDate;
  FollowupType? _selectedType;
  String? _selectedZoneId;
  String? _selectedStreetId;
  int? _selectedInactivityMonths;
  bool _isGeneratingReport = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        _fetchFollowups();
      }
    });
    context.read<ZoneBloc>().add(LoadZones());
    _fetchFollowups();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _fetchFollowups({bool forceSync = false}) {
    context.read<FollowupBloc>().add(
      SearchFollowups(
        date: _selectedDate,
        type: _selectedType,
        zoneId: _selectedZoneId,
        streetId: _selectedStreetId,
        inactivityMonths: _selectedInactivityMonths,
        isFamilyReport: _tabController.index == 0,
        forceSync: forceSync,
      ),
    );
  }

  Future<void> _exportToPdf(List<FollowupModel> followups, AppLocalizations l10n) async {
    setState(() => _isGeneratingReport = true);
    try {
      final filters = <String, String>{};
      if (_selectedDate != null) filters[l10n.followupDate] = DateFormat('dd/MM/yyyy').format(_selectedDate!);
      if (_selectedType != null) filters[l10n.followupType] = _getTypeLabel(_selectedType!, l10n);
      if (_selectedInactivityMonths != null) filters[l10n.inactivityPeriod] = _selectedInactivityMonths.toString();
      
      // Get Zone/Street names
      final zoneState = context.read<ZoneBloc>().state;
      if (zoneState is ZoneLoaded && _selectedZoneId != null) {
        final zone = zoneState.zones.firstWhere((z) => z.id == _selectedZoneId);
        filters[l10n.zoneName] = zone.name;
      }
      
      final streetState = context.read<StreetBloc>().state;
      if (streetState is StreetLoaded && _selectedStreetId != null) {
        final street = streetState.streets.firstWhere((s) => s.id == _selectedStreetId);
        filters[l10n.streetName] = street.name;
      }

      final pdfBytes = await ReportGenerator.generateFollowupPdf(
        followups: followups,
        filters: filters,
        l10n: l10n,
        isRtl: Localizations.localeOf(context).languageCode == 'ar',
      );

      await Printing.layoutPdf(
        onLayout: (format) async => pdfBytes,
        name: 'Followup_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.error(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingReport = false);
    }
  }

  Color _typeColor(FollowupType type) {
    if (_selectedInactivityMonths != null) return Colors.red.shade700;
    switch (type) {
      case FollowupType.phone:
        return Colors.blue.shade600;
      case FollowupType.visit:
        return Colors.green.shade600;
      case FollowupType.churchMeeting:
        return Colors.purple.shade600;
      case FollowupType.onlineCall:
        return Colors.teal.shade600;
      case FollowupType.birthday:
        return Colors.orange.shade600;
      case FollowupType.condolence:
        return Colors.blueGrey.shade600;
      case FollowupType.message:
        return Colors.indigo.shade600;
      case FollowupType.greeting:
        return Colors.amber.shade600;
      case FollowupType.image:
        return Colors.deepOrange.shade600;
      case FollowupType.unSpecified:
        return Colors.grey.shade600;
      default:
        return Colors.grey.shade600;
    }
  }

  String _getTypeLabel(FollowupType type, AppLocalizations l10n) {
    if (_selectedInactivityMonths != null) return l10n.inactivityPeriod;
    switch (type) {
      case FollowupType.phone:
        return l10n.typePhone;
      case FollowupType.visit:
        return l10n.typeVisit;
      case FollowupType.churchMeeting:
        return l10n.typeMeeting;
      case FollowupType.onlineCall:
        return l10n.typeOnline;
      case FollowupType.birthday:
        return l10n.typeBirthday;
      case FollowupType.condolence:
        return l10n.typeCondolence;
      case FollowupType.message:
        return l10n.typeMessage;
      case FollowupType.greeting:
        return l10n.typeGreeting;
      case FollowupType.image:
        return l10n.typeImage;
      case FollowupType.unSpecified:
        return l10n.unSpecified;
      default:
        return l10n.typeOther;
    }
  }

  IconData _typeIcon(FollowupType type) {
    if (_selectedInactivityMonths != null) return Icons.warning_amber_rounded;
    switch (type) {
      case FollowupType.phone:
        return Icons.phone;
      case FollowupType.visit:
        return Icons.home;
      case FollowupType.churchMeeting:
        return Icons.church;
      case FollowupType.onlineCall:
        return Icons.video_call;
      case FollowupType.birthday:
        return Icons.cake;
      case FollowupType.condolence:
        return Icons.favorite;
      case FollowupType.message:
        return Icons.message;
      case FollowupType.greeting:
        return Icons.celebration;
      case FollowupType.image:
        return Icons.image;
      case FollowupType.unSpecified:
        return Icons.help_outline;
      default:
        return Icons.note;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.followupReport),
        actions: [
          BlocBuilder<FollowupBloc, FollowupState>(
            builder: (context, state) {
              if (state is FollowupLoaded && state.followups.isNotEmpty) {
                return IconButton(
                  icon: _isGeneratingReport 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.picture_as_pdf),
                  onPressed: _isGeneratingReport ? null : () => _exportToPdf(state.followups, l10n),
                  tooltip: l10n.exportToPdf,
                );
              }
              return const SizedBox();
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _fetchFollowups(forceSync: true),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
          Material(
            color: theme.primaryColor,
            child: TabBar(
              controller: _tabController,
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [
                Tab(text: l10n.familyFollowups),
                Tab(text: l10n.memberFollowups),
              ],
            ),
          ),
          _buildFilters(l10n, theme),
          Expanded(
            child: BlocBuilder<FollowupBloc, FollowupState>(
              builder: (context, state) {
                if (state is FollowupLoading) {
                  return const Center(child: CircularProgressIndicator());
                } else if (state is FollowupLoaded) {
                  if (state.followups.isEmpty) {
                    return Center(child: Text(l10n.noFollowupsFound));
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.only(top: 8, bottom: 16),
                    itemCount: state.followups.length,
                    itemBuilder: (context, index) {
                      final followup = state.followups[index];
                      return _buildFollowupCard(followup, l10n, dateFormat);
                    },
                  );
                } else if (state is FollowupError) {
                  return Center(child: Text(l10n.error(state.message)));
                }
                return Container();
              },
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildFilters(AppLocalizations l10n, ThemeData theme) {
    final dateFormat = DateFormat('yyyy-MM-dd');
    return Container(
      padding: const EdgeInsets.all(16),
      color: theme.primaryColor.withAlpha(13), // 0.05 * 255 = ~13
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: _selectedInactivityMonths,
                  decoration: InputDecoration(
                    labelText: l10n.inactivityPeriod,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    border: const OutlineInputBorder(),
                  ),
                  style: TextStyle(
                    color: theme.textTheme.bodyLarge?.color,
                    fontSize: 14,
                  ),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l10n.allTime)),
                    DropdownMenuItem(
                      value: -1,
                      child: Text(l10n.neverFollowedUpFilter),
                    ),
                    DropdownMenuItem(
                      value: 3,
                      child: Text(l10n.moreThan3Months),
                    ),
                    DropdownMenuItem(
                      value: 6,
                      child: Text(l10n.moreThan6Months),
                    ),
                    DropdownMenuItem(
                      value: 9,
                      child: Text(l10n.moreThan9Months),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _selectedInactivityMonths = val;
                      if (val != null) {
                        _selectedDate = null;
                        _selectedType = null;
                      }
                    });
                    _fetchFollowups();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _selectedInactivityMonths != null
                          ? null
                          : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                              _fetchFollowups();
                            }
                          },
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(
                    _selectedDate == null
                        ? l10n.allTime
                        : dateFormat.format(_selectedDate!),
                  ),
                ),
              ),
              if (_selectedDate != null)
                IconButton(
                  onPressed: () {
                    setState(() => _selectedDate = null);
                    _fetchFollowups();
                  },
                  icon: const Icon(Icons.clear, size: 18),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<FollowupType?>(
                  value: _selectedType,
                  disabledHint: Text(l10n.allTypes),
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    border: OutlineInputBorder(),
                  ),
                  style: TextStyle(
                    color: theme.textTheme.bodyLarge?.color,
                    fontSize: 14,
                    overflow: TextOverflow.ellipsis,
                  ),
                  items:
                      _selectedInactivityMonths != null
                          ? null
                          : [
                            DropdownMenuItem(
                              value: null,
                              child: Text(l10n.allTypes),
                            ),
                            ...FollowupType.values.map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(_getTypeLabel(type, l10n)),
                              ),
                            ),
                          ],
                  onChanged:
                      _selectedInactivityMonths != null
                          ? null
                          : (val) {
                            setState(() => _selectedType = val);
                            _fetchFollowups();
                          },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: BlocBuilder<ZoneBloc, ZoneState>(
                  builder: (context, state) {
                    List<DropdownMenuItem<String?>> items = [
                      DropdownMenuItem(value: null, child: Text(l10n.allZones)),
                    ];
                    if (state is ZoneLoaded) {
                      items.addAll(
                        state.zones.map(
                          (z) => DropdownMenuItem(
                            value: z.id,
                            child: Text(z.name),
                          ),
                        ),
                      );
                    }
                    return DropdownButtonFormField<String?>(
                      value: _selectedZoneId,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(),
                      ),
                      style: TextStyle(
                        color: theme.textTheme.bodyLarge?.color,
                        fontSize: 14,
                        overflow: TextOverflow.ellipsis,
                      ),
                      items: items,
                      onChanged: (val) {
                        setState(() {
                          _selectedZoneId = val;
                          _selectedStreetId = null;
                        });
                        if (val != null) {
                          context.read<StreetBloc>().add(
                            LoadStreets(zoneId: val),
                          );
                        }
                        _fetchFollowups();
                      },
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BlocBuilder<StreetBloc, StreetState>(
                  builder: (context, state) {
                    List<DropdownMenuItem<String?>> items = [
                      DropdownMenuItem(
                        value: null,
                        child: Text(l10n.allStreets),
                      ),
                    ];
                    if (state is StreetLoaded && _selectedZoneId != null) {
                      items.addAll(
                        state.streets.map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(s.name),
                          ),
                        ),
                      );
                    }
                    return DropdownButtonFormField<String?>(
                      value: _selectedStreetId,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(),
                      ),
                      style: TextStyle(
                        color: theme.textTheme.bodyLarge?.color,
                        fontSize: 14,
                        overflow: TextOverflow.ellipsis,
                      ),
                      items: items,
                      onChanged: (val) {
                        setState(() => _selectedStreetId = val);
                        _fetchFollowups();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFollowupCard(
    FollowupModel followup,
    AppLocalizations l10n,
    DateFormat dateFormat,
  ) {
    final typeColor = _typeColor(followup.type);
    final typeLabel = _getTypeLabel(followup.type, l10n);

    // Neglect-specific subtitle and notes
    String subtitleText;
    String notesText;

    if (_selectedInactivityMonths != null) {
      if (followup.notes == 'NEVER') {
        subtitleText = l10n.neverFollowedUp;
        notesText = '';
      } else {
        subtitleText = l10n.lastFollowedUpOn(
          dateFormat.format(followup.followupDate),
        );
        notesText = '';
      }
    } else {
      subtitleText =
          "${_getTypeLabel(followup.type, l10n)} | ${dateFormat.format(followup.followupDate)}";
      notesText = followup.notes;
    }

    return Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          DetailViewSheet.show(
            context,
            title: typeLabel,
            items: [
              DetailItem(l10n.familyName, followup.familyName ?? l10n.unknown),
              if (followup.memberName != null)
                DetailItem(l10n.members, followup.memberName!),
              DetailItem(
                _selectedInactivityMonths != null
                    ? l10n.inactivityPeriod
                    : l10n.followupType,
                typeLabel,
              ),
              if (_selectedInactivityMonths == null)
                DetailItem(
                  l10n.followupDate,
                  dateFormat.format(followup.followupDate),
                ),
              if (_selectedInactivityMonths == null)
                DetailItem(l10n.followupNotes, followup.notes),
              if (_selectedInactivityMonths != null &&
                  followup.notes != 'NEVER')
                DetailItem(
                  l10n.lastFollowedUpOn(''),
                  dateFormat.format(followup.followupDate),
                ),
              if (_selectedInactivityMonths == null)
                DetailItem(
                  l10n.createdAt,
                  dateFormat.format(followup.createdAt),
                ),
            ],
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border(left: BorderSide(color: typeColor, width: 6)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              backgroundColor: typeColor.withAlpha(26), // 0.1 * 255 = ~26
              child: Icon(_typeIcon(followup.type), color: typeColor),
            ),
            title: Text(
              "${followup.familyName ?? l10n.unknown}${followup.memberName != null ? ' - ${followup.memberName}' : ''}",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  subtitleText,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                if (notesText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    notesText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
