import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NovoAgendamento extends StatefulWidget {
  const NovoAgendamento({super.key});

  @override
  State<NovoAgendamento> createState() => _NovoAgendamentoState();
}

class _NovoAgendamentoState extends State<NovoAgendamento> {
  final nomeController = TextEditingController();
  final telefoneController = TextEditingController();

  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  DateTime? dataSelecionada;
  String? horarioSelecionado;
  String duracao = '1 hora';

  List<String> horariosDisponiveis = [];

  bool carregando = false;
  bool carregandoHorarios = false;

  final Map<int, String> nomesDias = {
    DateTime.monday: 'Segunda-feira',
    DateTime.tuesday: 'Terça-feira',
    DateTime.wednesday: 'Quarta-feira',
    DateTime.thursday: 'Quinta-feira',
    DateTime.friday: 'Sexta-feira',
    DateTime.saturday: 'Sábado',
    DateTime.sunday: 'Domingo',
  };

  void mostrarMensagem(String mensagem) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem), duration: const Duration(seconds: 4)),
    );
  }

  int get minutosDuracao {
    return duracao == '1 hora' ? 60 : 90;
  }

  DateTime converterHorario(DateTime data, String horario) {
    final partes = horario.split(':');

    return DateTime(
      data.year,
      data.month,
      data.day,
      int.parse(partes[0]),
      int.parse(partes[1]),
    );
  }

  Future<Map<String, dynamic>?> carregarConfiguracao() async {
    final documento = await firestore
        .collection('configuracoes')
        .doc('horarios')
        .get();

    if (!documento.exists) {
      return null;
    }

    return documento.data();
  }

  Future<void> selecionarData() async {
    final hoje = DateTime.now();

    final data = await showDatePicker(
      context: context,
      initialDate: dataSelecionada ?? hoje,
      firstDate: DateTime(hoje.year, hoje.month, hoje.day),
      lastDate: hoje.add(const Duration(days: 365)),
    );

    if (data != null && mounted) {
      setState(() {
        dataSelecionada = data;
        horarioSelecionado = null;
        horariosDisponiveis = [];
      });

      await carregarHorariosDisponiveis();
    }
  }

  Future<void> carregarHorariosDisponiveis() async {
    if (dataSelecionada == null) return;

    setState(() {
      carregandoHorarios = true;
      horarioSelecionado = null;
      horariosDisponiveis = [];
    });

    try {
      final configuracao = await carregarConfiguracao();

      if (configuracao == null) {
        mostrarMensagem('Configure os horários de funcionamento primeiro.');
        return;
      }

      final diasAtivos = Map<String, dynamic>.from(
        configuracao['diasAtivos'] ?? {},
      );

      final nomeDia = nomesDias[dataSelecionada!.weekday]!;

      if (diasAtivos[nomeDia] != true) {
        mostrarMensagem('O society estará fechado nesse dia.');
        return;
      }

      final abertura = configuracao['abertura'] as String?;
      final fechamento = configuracao['fechamento'] as String?;

      if (abertura == null || fechamento == null) {
        mostrarMensagem('Configure a abertura e o fechamento.');
        return;
      }

      final inicioExpediente = converterHorario(dataSelecionada!, abertura);

      final fimExpediente = converterHorario(dataSelecionada!, fechamento);

      if (!fimExpediente.isAfter(inicioExpediente)) {
        mostrarMensagem('Os horários de funcionamento estão inválidos.');
        return;
      }

      final inicioDia = DateTime(
        dataSelecionada!.year,
        dataSelecionada!.month,
        dataSelecionada!.day,
      );

      final fimDia = inicioDia.add(const Duration(days: 1));

      final existentes = await firestore
          .collection('agendamentos')
          .where(
            'inicio',
            isGreaterThanOrEqualTo: Timestamp.fromDate(inicioDia),
          )
          .where('inicio', isLessThan: Timestamp.fromDate(fimDia))
          .get();

      final horarios = <String>[];

      DateTime inicio = inicioExpediente;

      while (true) {
        final fim = inicio.add(Duration(minutes: minutosDuracao));

        if (fim.isAfter(fimExpediente)) {
          break;
        }

        // Não oferece horários que já passaram.
        if (inicio.isAfter(DateTime.now())) {
          final conflito = existentes.docs.any((doc) {
            final dados = doc.data();

            final status = (dados['status'] ?? '').toString().toLowerCase();

            if (status == 'cancelado' || status == 'cancelada') {
              return false;
            }

            if (dados['inicio'] is! Timestamp || dados['fim'] is! Timestamp) {
              return false;
            }

            final reservaInicio = (dados['inicio'] as Timestamp).toDate();

            final reservaFim = (dados['fim'] as Timestamp).toDate();

            return inicio.isBefore(reservaFim) && fim.isAfter(reservaInicio);
          });

          if (!conflito) {
            horarios.add(
              '${inicio.hour.toString().padLeft(2, '0')}:'
              '${inicio.minute.toString().padLeft(2, '0')}',
            );
          }
        }

        // Gera opções de início de hora em hora.
        inicio = inicio.add(const Duration(hours: 1));
      }

      if (!mounted) return;

      setState(() {
        horariosDisponiveis = horarios;
      });

      if (horarios.isEmpty) {
        mostrarMensagem(
          'Não existem horários disponíveis para essa data e duração.',
        );
      }
    } on FirebaseException catch (e) {
      mostrarMensagem('Erro ao consultar Firebase: ${e.message ?? e.code}');
    } catch (e) {
      mostrarMensagem('Erro ao carregar horários: $e');
    } finally {
      if (mounted) {
        setState(() {
          carregandoHorarios = false;
        });
      }
    }
  }

  Future<void> salvarAgendamento() async {
    if (carregando) return;

    if (nomeController.text.trim().isEmpty) {
      mostrarMensagem('Digite o nome do cliente.');
      return;
    }

    if (telefoneController.text.trim().isEmpty) {
      mostrarMensagem('Digite o telefone do cliente.');
      return;
    }

    if (dataSelecionada == null) {
      mostrarMensagem('Escolha a data do agendamento.');
      return;
    }

    if (horarioSelecionado == null) {
      mostrarMensagem('Escolha um horário disponível.');
      return;
    }

    setState(() {
      carregando = true;
    });

    try {
      // Consulta novamente as configurações antes de salvar.
      final configuracao = await carregarConfiguracao();

      if (configuracao == null) {
        mostrarMensagem('Configure os horários de funcionamento.');
        return;
      }

      final diasAtivos = Map<String, dynamic>.from(
        configuracao['diasAtivos'] ?? {},
      );

      final nomeDia = nomesDias[dataSelecionada!.weekday]!;

      if (diasAtivos[nomeDia] != true) {
        mostrarMensagem('Esse dia não está disponível para agendamento.');
        return;
      }

      final abertura = configuracao['abertura'] as String?;
      final fechamento = configuracao['fechamento'] as String?;

      if (abertura == null || fechamento == null) {
        mostrarMensagem('Horários de funcionamento não configurados.');
        return;
      }

      final inicioExpediente = converterHorario(dataSelecionada!, abertura);

      final fimExpediente = converterHorario(dataSelecionada!, fechamento);

      final inicio = converterHorario(dataSelecionada!, horarioSelecionado!);

      final fim = inicio.add(Duration(minutes: minutosDuracao));

      if (inicio.isBefore(inicioExpediente) || fim.isAfter(fimExpediente)) {
        mostrarMensagem(
          'O agendamento precisa estar dentro do horário de funcionamento.',
        );
        return;
      }

      if (!horariosDisponiveis.contains(horarioSelecionado)) {
        mostrarMensagem(
          'Esse horário não está mais disponível. Consulte novamente.',
        );
        return;
      }

      // Consulta novamente as reservas para evitar conflitos.
      final inicioDia = DateTime(inicio.year, inicio.month, inicio.day);

      final fimDia = inicioDia.add(const Duration(days: 1));

      final existentes = await firestore
          .collection('agendamentos')
          .where(
            'inicio',
            isGreaterThanOrEqualTo: Timestamp.fromDate(inicioDia),
          )
          .where('inicio', isLessThan: Timestamp.fromDate(fimDia))
          .get();

      final conflito = existentes.docs.any((doc) {
        final dados = doc.data();

        final status = (dados['status'] ?? '').toString().toLowerCase();

        if (status == 'cancelado' || status == 'cancelada') {
          return false;
        }

        if (dados['inicio'] is! Timestamp || dados['fim'] is! Timestamp) {
          return false;
        }

        final reservaInicio = (dados['inicio'] as Timestamp).toDate();

        final reservaFim = (dados['fim'] as Timestamp).toDate();

        return inicio.isBefore(reservaFim) && fim.isAfter(reservaInicio);
      });

      if (conflito) {
        mostrarMensagem('Esse horário acabou de ser reservado. Escolha outro.');

        await carregarHorariosDisponiveis();
        return;
      }

      await firestore.collection('agendamentos').add({
        'cliente': nomeController.text.trim(),
        'telefone': telefoneController.text.trim(),
        'inicio': Timestamp.fromDate(inicio),
        'fim': Timestamp.fromDate(fim),
        'duracao': duracao,
        'status': 'confirmado',
        'criadoEm': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      mostrarMensagem('Agendamento salvo com sucesso!');

      Navigator.pop(context);
    } on FirebaseException catch (e) {
      mostrarMensagem('Erro no Firebase: ${e.message ?? e.code}');
    } catch (e) {
      mostrarMensagem('Erro ao salvar: $e');
    } finally {
      if (mounted) {
        setState(() {
          carregando = false;
        });
      }
    }
  }

  @override
  void dispose() {
    nomeController.dispose();
    telefoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      appBar: AppBar(
        title: const Text('Novo agendamento'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dados do cliente',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 20),

            TextField(
              controller: nomeController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nome do cliente',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: telefoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telefone / WhatsApp',
                prefixIcon: Icon(Icons.phone),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Data do agendamento',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: carregando || carregandoHorarios
                    ? null
                    : selecionarData,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  dataSelecionada == null
                      ? 'Escolher data'
                      : '${dataSelecionada!.day.toString().padLeft(2, '0')}/'
                            '${dataSelecionada!.month.toString().padLeft(2, '0')}/'
                            '${dataSelecionada!.year}',
                ),
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Duração da reserva',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),

            RadioListTile<String>(
              title: const Text('1 hora'),
              value: '1 hora',
              groupValue: duracao,
              onChanged: carregando || carregandoHorarios
                  ? null
                  : (valor) async {
                      setState(() {
                        duracao = valor!;
                      });

                      if (dataSelecionada != null) {
                        await carregarHorariosDisponiveis();
                      }
                    },
            ),

            RadioListTile<String>(
              title: const Text('1 hora e 30 minutos'),
              value: '1 hora e 30 minutos',
              groupValue: duracao,
              onChanged: carregando || carregandoHorarios
                  ? null
                  : (valor) async {
                      setState(() {
                        duracao = valor!;
                      });

                      if (dataSelecionada != null) {
                        await carregarHorariosDisponiveis();
                      }
                    },
            ),

            const SizedBox(height: 20),

            const Text(
              'Horário de início',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),

            const SizedBox(height: 10),

            if (carregandoHorarios)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              )
            else
              DropdownButtonFormField<String>(
                value: horarioSelecionado,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Escolha um horário disponível',
                  border: OutlineInputBorder(),
                ),
                items: horariosDisponiveis.map((horario) {
                  return DropdownMenuItem<String>(
                    value: horario,
                    child: Text(horario),
                  );
                }).toList(),
                onChanged: carregando || horariosDisponiveis.isEmpty
                    ? null
                    : (valor) {
                        setState(() {
                          horarioSelecionado = valor;
                        });
                      },
              ),

            if (dataSelecionada == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Escolha uma data para consultar os horários.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),

            if (dataSelecionada != null &&
                !carregandoHorarios &&
                horariosDisponiveis.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Nenhum horário disponível para essa seleção.',
                  style: TextStyle(color: Colors.red),
                ),
              ),

            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: carregando || carregandoHorarios
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        salvarAgendamento();
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: carregando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  carregando ? 'Salvando...' : 'Salvar agendamento',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
