import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:careconnect/data/models/medication_model.dart';
import 'package:careconnect/data/services/medication_service.dart';

class EditMedicationPage extends StatefulWidget {
  final Medication medication;

  const EditMedicationPage({
    super.key,
    required this.medication,
  });

  @override
  State<EditMedicationPage> createState() => _EditMedicationPageState();
}

class _EditMedicationPageState extends State<EditMedicationPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtl = TextEditingController();
  final _instructionsCtl = TextEditingController();
  final _timesCtl = TextEditingController();

  late String _dosage;
  late String _frequency;
  late DateTime _startDate;
  late DateTime _endDate;

  final MedicationService _service = MedicationService();
  final DateFormat _dateFmt = DateFormat('MMM dd, yyyy');

  @override
  void initState() {
    super.initState();

    final m = widget.medication;
    _nameCtl.text = m.name;
    _instructionsCtl.text = m.instructions ?? '';
    _dosage = m.dosage;
    _frequency = m.frequency;
    _startDate = m.startDate;
    _endDate = m.endDate;
    // Isi times ke text field
    _timesCtl.text = m.times.join(', ');
  }


  void _updateTimesDisplay() {
    List<String> newTimes;
    switch (_frequency) {
      case '1 time daily':
        newTimes = ['8:00 AM'];
        break;
      case '2 times daily':
        newTimes = ['8:00 AM', '8:00 PM'];
        break;
      case '3 times daily':
        newTimes = ['8:00 AM', '2:00 PM', '8:00 PM'];
        break;
      case '4 times daily':
        newTimes = ['9:00 AM', '1:00 PM', '5:00 PM', '9:00 PM'];
        break;
      default:
        newTimes = [];
    }
    // Hanya update kalau user tak edit manual (field masih sama dengan default)
    if (_timesCtl.text == widget.medication.times.join(', ') ||
        _timesCtl.text.isEmpty ||
        _timesCtl.text == newTimes.join(', ')) {
      _timesCtl.text = newTimes.join(', ');
    }
  }

  Future<void> _pickStartDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _startDate = d);
  }

  Future<void> _pickEndDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _endDate = d);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final updatedMed = widget.medication.copyWith(
      name: _nameCtl.text.trim(),
      dosage: _dosage,
      frequency: _frequency,
      times: _timesCtl.text.split(',').map((t) => t.trim()).toList(),
      startDate: _startDate,
      endDate: _endDate,
      instructions: _instructionsCtl.text.trim(),
    );

    try {
      // 2. Update data ke Firestore
      await _service.updateMedication(widget.medication.id!, updatedMed.toMap());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Medication updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Medication'),
        backgroundColor: const Color(0xFF1F3A93),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtl,
                decoration: const InputDecoration(labelText: 'Medication name'),
                validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter medication name' : null,
              ),
              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                initialValue: _dosage,
                decoration: const InputDecoration(labelText: 'Dosage'),
                items: List.generate(5, (i) {
                  final n = i + 1;
                  return DropdownMenuItem(
                    value: '$n pill${n > 1 ? 's' : ''}',
                    child: Text('$n pill${n > 1 ? 's' : ''}'),
                  );
                }),
                onChanged: (v) => setState(() => _dosage = v!),
              ),
              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                initialValue: _frequency,
                decoration: const InputDecoration(labelText: 'Frequency'),
                items: const [
                  DropdownMenuItem(value: '1 time daily', child: Text('1 time daily')),
                  DropdownMenuItem(value: '2 times daily', child: Text('2 times daily')),
                  DropdownMenuItem(value: '3 times daily', child: Text('3 times daily')),
                  DropdownMenuItem(value: '4 times daily', child: Text('4 times daily')),
                ],
                onChanged: (v) {
                  setState(() {
                    _frequency = v!;
                    _updateTimesDisplay(); // Auto update times kalau belum diedit manual
                  });
                },
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _timesCtl,
                decoration: const InputDecoration(
                  labelText: 'Time(s)',
                  hintText: 'e.g. 8:00 AM, 8:00 PM',
                ),
                validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter time(s)' : null,
              ),
              const SizedBox(height: 16),

              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Treatment Period',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(child: Text('Start: ${_dateFmt.format(_startDate)}')),
                  TextButton(onPressed: _pickStartDate, child: const Text('Pick')),
                ],
              ),
              Row(
                children: [
                  Expanded(child: Text('End: ${_dateFmt.format(_endDate)}')),
                  TextButton(onPressed: _pickEndDate, child: const Text('Pick')),
                ],
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _instructionsCtl,
                decoration: const InputDecoration(labelText: 'Instructions (optional)'),
                maxLines: 3,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1F3A93),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Update'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameCtl.dispose();
    _instructionsCtl.dispose();
    _timesCtl.dispose();
    super.dispose();
  }
}