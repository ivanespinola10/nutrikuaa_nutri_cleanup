class NutriI18n {
  static String _languageCode = 'es';

  static String get languageCode => _languageCode;

  static void setLanguage(String languageCode) {
    _languageCode = const ['es', 'en', 'pt'].contains(languageCode)
        ? languageCode
        : 'es';
  }

  static String t(String es) {
    if (_languageCode == 'es') return es;
    final entry = _translations[es];
    if (entry == null) return es;
    return entry[_languageCode] ?? es;
  }

  static String format(String es, Map<String, Object?> values) {
    var value = t(es);
    for (final entry in values.entries) {
      value = value.replaceAll('{${entry.key}}', '${entry.value ?? ''}');
    }
    return value;
  }

  static String day(String canonical) => t(canonical);
  static String meal(String canonical) => t(canonical);

  static const Map<String, Map<String, String>> _translations = {
    'Mostrar más recetas': {
      'en': 'Show more recipes',
      'pt': 'Mostrar mais receitas',
    },
    'No se pudo calcular esta receta. Revisa sus ingredientes.': {
      'en': 'Unable to calculate this recipe. Review its ingredients.',
      'pt': 'Não foi possível calcular esta receita. Revise os ingredientes.',
    },
    'Aporte estimado de las porciones elegidas': {
      'en': 'Estimated nutrition for selected servings',
      'pt': 'Contribuição estimada das porções escolhidas',
    },
    'No hay recetas que coincidan.': {
      'en': 'No matching recipes.',
      'pt': 'Nenhuma receita correspondente.',
    },
    'Receta utilizada en un plan': {
      'en': 'Recipe used in a plan',
      'pt': 'Receita utilizada em um plano',
    },
    'Duplica la receta para editarla sin alterar el plan original.': {
      'en': 'Duplicate this recipe to edit it without changing the original plan.',
      'pt': 'Duplique a receita para editá-la sem alterar o plano original.',
    },
    'Falta un ingrediente de esta receta.': {
      'en': 'An ingredient is missing from this recipe.',
      'pt': 'Falta um ingrediente desta receita.',
    },
    'El rendimiento debe ser mayor que cero.': {
      'en': 'Yield must be greater than zero.',
      'pt': 'O rendimento deve ser maior que zero.',
    },
    'Peso final por porción: {grams} g': {
      'en': 'Final weight per serving: {grams} g',
      'pt': 'Peso final por porção: {grams} g',
    },
    'Por 100 g de rendimiento final, sin ajuste por retención de nutrientes.': {
      'en': 'Per 100 g of final yield, without nutrient retention adjustment.',
      'pt': 'Por 100 g de rendimento final, sem ajuste de retenção de nutrientes.',
    },
    'parcial': {'en': 'partial', 'pt': 'parcial'},
    'Composición incompleta en {count} día(s). Los subtotales parciales no confirman el cumplimiento de objetivos.': {
      'en': 'Incomplete composition on {count} day(s). Partial subtotals do not confirm target achievement.',
      'pt': 'Composição incompleta em {count} dia(s). Subtotais parciais não confirmam o cumprimento das metas.',
    },
    'Todavía no hay pacientes. Crea el primero para empezar a planificar.': {
      'en': 'There are no patients yet. Create one to start planning.',
      'pt': 'Ainda não há pacientes. Crie um para começar a planejar.',
    },
    'Planificar para este paciente': {
      'en': 'Plan for this patient',
      'pt': 'Planejar para este paciente',
    },
    'Revisar y exportar': {
      'en': 'Review and export',
      'pt': 'Revisar e exportar',
    },
    'Días con comidas: {count} de 7': {
      'en': 'Days with meals: {count} of 7',
      'pt': 'Dias com refeições: {count} de 7',
    },
    'Días planificados: {count} de 7': {
      'en': 'Planned days: {count} of 7',
      'pt': 'Dias planejados: {count} de 7',
    },
    'Días planificados: {count} de 7.': {
      'en': 'Planned days: {count} of 7.',
      'pt': 'Dias planejados: {count} de 7.',
    },
    'Pendiente': {'en': 'Pending', 'pt': 'Pendente'},
    'Más': {'en': 'More', 'pt': 'Mais'},
    'El plan está vacío': {
      'en': 'The plan is empty',
      'pt': 'O plano está vazio',
    },
    'Agrega al menos un alimento o receta antes de generar el PDF.': {
      'en': 'Add at least one food or recipe before generating the PDF.',
      'pt': 'Adicione pelo menos um alimento ou receita antes de gerar o PDF.',
    },
    'Revisar plan': {'en': 'Review plan', 'pt': 'Revisar plano'},
    'Revisa el plan antes de entregarlo': {
      'en': 'Review the plan before delivering it',
      'pt': 'Revise o plano antes de entregá-lo',
    },
    'Un día se aleja más del 15 % del objetivo de energía. Revisa las cantidades.': {
      'en':
          'One day differs by more than 15% from the energy target. Review the amounts.',
      'pt':
          'Um dia difere mais de 15% da meta de energia. Revise as quantidades.',
    },
    '{count} días se alejan más del 15 % del objetivo de energía. Revisa las cantidades.': {
      'en':
          '{count} days differ by more than 15% from the energy target. Review the amounts.',
      'pt':
          '{count} dias diferem mais de 15% da meta de energia. Revise as quantidades.',
    },
    'Volver al plan': {'en': 'Back to plan', 'pt': 'Voltar ao plano'},
    'Continuar a vista previa': {
      'en': 'Continue to preview',
      'pt': 'Continuar para prévia',
    },
    'Introduce kcal y macronutrientes válidos por 100 g.': {
      'en': 'Enter valid calories and macronutrients per 100 g.',
      'pt': 'Informe calorias e macronutrientes válidos por 100 g.',
    },
    'Nueva versión guardada. Los planes anteriores conservan los valores originales.': {
      'en': 'New version saved. Earlier plans keep their original values.',
      'pt': 'Nova versão salva. Planos anteriores mantêm os valores originais.',
    },
    'Edita la ficha en el bloque 2 de esta página.': {
      'en': 'Edit the food in section 2 of this page.',
      'pt': 'Edite o alimento na seção 2 desta página.',
    },
    'Editando ficha de tu biblioteca': {
      'en': 'Editing a food from your library',
      'pt': 'Editando um alimento da sua biblioteca',
    },
    'Cancelar edición': {'en': 'Cancel edit', 'pt': 'Cancelar edição'},
    'Editar ficha': {'en': 'Edit food', 'pt': 'Editar alimento'},
    'Planificador': {'en': 'Planner', 'pt': 'Planejador'},
    'Pacientes': {'en': 'Patients', 'pt': 'Pacientes'},
    'Recetas': {'en': 'Recipes', 'pt': 'Receitas'},
    'Documentos': {'en': 'Documents', 'pt': 'Documentos'},
    'Biblioteca': {'en': 'Library', 'pt': 'Biblioteca'},
    'Configuración': {'en': 'Settings', 'pt': 'Configurações'},
    'Planificador semanal': {
      'en': 'Weekly planner',
      'pt': 'Planejador semanal',
    },
    'Actualizar pacientes y planes': {
      'en': 'Refresh patients and plans',
      'pt': 'Atualizar pacientes e planos',
    },
    'Todavía no hay pacientes. Créalo primero en Biblioteca.': {
      'en': 'There are no patients yet. Create one first in Library.',
      'pt': 'Ainda não há pacientes. Crie um primeiro na Biblioteca.',
    },
    'Actualizar pacientes': {
      'en': 'Refresh patients',
      'pt': 'Atualizar pacientes',
    },
    'Paciente': {'en': 'Patient', 'pt': 'Paciente'},
    'Semana': {'en': 'Week', 'pt': 'Semana'},
    'Elegir semana': {'en': 'Choose week', 'pt': 'Escolher semana'},
    'Mes anterior': {'en': 'Previous month', 'pt': 'Mês anterior'},
    'Mes siguiente': {'en': 'Next month', 'pt': 'Próximo mês'},
    'Semana actual': {'en': 'Current week', 'pt': 'Semana atual'},
    'Abrir semana': {'en': 'Open week', 'pt': 'Abrir semana'},
    'Crear semana': {'en': 'Create week', 'pt': 'Criar semana'},
    'Ya hay un plan para esta semana.': {
      'en': 'A plan already exists for this week.',
      'pt': 'Já existe um plano para esta semana.',
    },
    'Nueva semana': {'en': 'New week', 'pt': 'Nova semana'},
    'Duplicar semana': {'en': 'Duplicate week', 'pt': 'Duplicar semana'},
    'Lista de compras': {'en': 'Shopping list', 'pt': 'Lista de compras'},
    'Suma de los alimentos y recetas del plan. Revisa cantidades, preparaciones y desperdicio antes de comprar.': {
      'en':
          'Totals from the foods and recipes in this plan. Check amounts, preparation and waste before buying.',
      'pt':
          'Soma dos alimentos e receitas do plano. Confira quantidades, preparo e desperdício antes da compra.',
    },
    'Aún no hay alimentos en esta semana.': {
      'en': 'No foods have been added to this week yet.',
      'pt': 'Ainda não há alimentos nesta semana.',
    },
    'Copiar lista': {'en': 'Copy list', 'pt': 'Copiar lista'},
    'Lista copiada.': {'en': 'List copied.', 'pt': 'Lista copiada.'},
    'Cerrar': {'en': 'Close', 'pt': 'Fechar'},
    'Este paciente todavía no tiene una semana de alimentación.': {
      'en': 'This patient does not have a meal week yet.',
      'pt': 'Este paciente ainda não tem uma semana alimentar.',
    },
    'Crear primera semana': {
      'en': 'Create first week',
      'pt': 'Criar primeira semana',
    },
    'Resumen semanal': {'en': 'Weekly summary', 'pt': 'Resumo semanal'},
    'Energía': {'en': 'Energy', 'pt': 'Energia'},
    'Proteína': {'en': 'Protein', 'pt': 'Proteína'},
    'Carbohidratos': {'en': 'Carbohydrates', 'pt': 'Carboidratos'},
    'Grasas': {'en': 'Fat', 'pt': 'Gorduras'},
    'Fibra': {'en': 'Fiber', 'pt': 'Fibra'},
    'Sodio': {'en': 'Sodium', 'pt': 'Sódio'},
    'Alimentos': {'en': 'Foods', 'pt': 'Alimentos'},
    'Buscar receta': {'en': 'Search recipe', 'pt': 'Buscar receita'},
    'Buscar alimento': {'en': 'Search food', 'pt': 'Buscar alimento'},
    'Buscar': {'en': 'Search', 'pt': 'Buscar'},
    'Porción doméstica': {'en': 'Household portion', 'pt': 'Porção caseira'},
    'Cantidad': {'en': 'Amount', 'pt': 'Quantidade'},
    'Medida': {'en': 'Measure', 'pt': 'Medida'},
    'Cantidad en gramos': {
      'en': 'Amount in grams',
      'pt': 'Quantidade em gramas',
    },
    'Agregar': {'en': 'Add', 'pt': 'Adicionar'},
    'Busca un alimento de tu biblioteca o del catálogo oficial.': {
      'en': 'Search for a food in your library or the official catalog.',
      'pt': 'Busque um alimento na sua biblioteca ou no catálogo oficial.',
    },
    'Biblioteca profesional': {
      'en': 'Professional library',
      'pt': 'Biblioteca profissional',
    },
    'Elegido': {'en': 'Selected', 'pt': 'Selecionado'},
    'Elegir': {'en': 'Select', 'pt': 'Selecionar'},
    'No hay recetas para esta búsqueda. Las recetas guardadas podrán reutilizarse aquí.': {
      'en': 'No recipes match this search. Saved recipes can be reused here.',
      'pt':
          'Nenhuma receita corresponde a esta busca. Receitas salvas podem ser reutilizadas aqui.',
    },
    'Copiar comida a otro día': {
      'en': 'Copy meal to another day',
      'pt': 'Copiar refeição para outro dia',
    },
    'Seleccionada': {'en': 'Selected', 'pt': 'Selecionada'},
    'Agregar aquí': {'en': 'Add here', 'pt': 'Adicionar aqui'},
    'Sin alimentos ni recetas.': {
      'en': 'No foods or recipes.',
      'pt': 'Sem alimentos ou receitas.',
    },
    'Elemento': {'en': 'Item', 'pt': 'Item'},
    'Eliminar': {'en': 'Delete', 'pt': 'Excluir'},
    'Lunes': {'en': 'Monday', 'pt': 'Segunda-feira'},
    'Martes': {'en': 'Tuesday', 'pt': 'Terça-feira'},
    'Miércoles': {'en': 'Wednesday', 'pt': 'Quarta-feira'},
    'Jueves': {'en': 'Thursday', 'pt': 'Quinta-feira'},
    'Viernes': {'en': 'Friday', 'pt': 'Sexta-feira'},
    'Sábado': {'en': 'Saturday', 'pt': 'Sábado'},
    'Domingo': {'en': 'Sunday', 'pt': 'Domingo'},
    'Desayuno': {'en': 'Breakfast', 'pt': 'Café da manhã'},
    'Media mañana': {'en': 'Morning snack', 'pt': 'Lanche da manhã'},
    'Almuerzo': {'en': 'Lunch', 'pt': 'Almoço'},
    'Merienda': {'en': 'Afternoon snack', 'pt': 'Lanche da tarde'},
    'Cena': {'en': 'Dinner', 'pt': 'Jantar'},
    'Primero crea o selecciona un paciente.': {
      'en': 'Create or select a patient first.',
      'pt': 'Primeiro crie ou selecione um paciente.',
    },
    'Semana creada con 7 días y 5 comidas por día.': {
      'en': 'Week created with 7 days and 5 meals per day.',
      'pt': 'Semana criada com 7 dias e 5 refeições por dia.',
    },
    'Crea una semana primero.': {
      'en': 'Create a week first.',
      'pt': 'Crie uma semana primeiro.',
    },
    'Selecciona una receta.': {
      'en': 'Select a recipe.',
      'pt': 'Selecione uma receita.',
    },
    'Las porciones deben ser mayores que cero.': {
      'en': 'Servings must be greater than zero.',
      'pt': 'As porções devem ser maiores que zero.',
    },
    'Selecciona un alimento.': {
      'en': 'Select a food.',
      'pt': 'Selecione um alimento.',
    },
    'Los gramos deben ser mayores que cero.': {
      'en': 'Grams must be greater than zero.',
      'pt': 'Os gramas devem ser maiores que zero.',
    },
    'Editar cantidad': {'en': 'Edit amount', 'pt': 'Editar quantidade'},
    'Editar porciones': {'en': 'Edit servings', 'pt': 'Editar porções'},
    'Gramos': {'en': 'Grams', 'pt': 'Gramas'},
    'Porciones': {'en': 'Servings', 'pt': 'Porções'},
    'Cancelar': {'en': 'Cancel', 'pt': 'Cancelar'},
    'Guardar': {'en': 'Save', 'pt': 'Salvar'},
    'Cantidad actualizada.': {
      'en': 'Amount updated.',
      'pt': 'Quantidade atualizada.',
    },
    'Vaciar comida': {'en': 'Clear meal', 'pt': 'Esvaziar refeição'},
    'Vaciar': {'en': 'Clear', 'pt': 'Esvaziar'},
    'Semana duplicada.': {'en': 'Week duplicated.', 'pt': 'Semana duplicada.'},
    'Elemento eliminado del plan.': {
      'en': 'Item removed from plan.',
      'pt': 'Item removido do plano.',
    },

    'Nuevo paciente': {'en': 'New patient', 'pt': 'Novo paciente'},
    'Todavía no hay pacientes.': {
      'en': 'There are no patients yet.',
      'pt': 'Ainda não há pacientes.',
    },
    'Activo': {'en': 'Active', 'pt': 'Ativo'},
    'Archivado': {'en': 'Archived', 'pt': 'Arquivado'},
    'Ficha del paciente': {'en': 'Patient profile', 'pt': 'Ficha do paciente'},
    'Nombre': {'en': 'First name', 'pt': 'Nome'},
    'Apellido': {'en': 'Last name', 'pt': 'Sobrenome'},
    'Fecha de nacimiento': {'en': 'Date of birth', 'pt': 'Data de nascimento'},
    'Sexo (opcional)': {'en': 'Sex (optional)', 'pt': 'Sexo (opcional)'},
    'Femenino': {'en': 'Female', 'pt': 'Feminino'},
    'Masculino': {'en': 'Male', 'pt': 'Masculino'},
    'Otro': {'en': 'Other', 'pt': 'Outro'},
    'Teléfono': {'en': 'Phone', 'pt': 'Telefone'},
    'Notas profesionales': {
      'en': 'Professional notes',
      'pt': 'Notas profissionais',
    },
    'Paciente activo': {'en': 'Active patient', 'pt': 'Paciente ativo'},
    'Crear paciente': {'en': 'Create patient', 'pt': 'Criar paciente'},
    'Guardar ficha y objetivos': {
      'en': 'Save profile and targets',
      'pt': 'Salvar ficha e metas',
    },
    'Objetivos nutricionales diarios': {
      'en': 'Daily nutrition targets',
      'pt': 'Metas nutricionais diárias',
    },
    'Los objetivos los define el profesional. Nutrikuaa los usa para comparar el plan.': {
      'en':
          'Targets are defined by the professional. Nutrikuaa uses them to compare the plan.',
      'pt':
          'As metas são definidas pelo profissional. Nutrikuaa as usa para comparar o plano.',
    },
    'Evaluación antropométrica': {
      'en': 'Anthropometric assessment',
      'pt': 'Avaliação antropométrica',
    },
    'Registro longitudinal. El IMC se muestra solo como cálculo kg/m².': {
      'en': 'Longitudinal record. BMI is shown only as a kg/m² calculation.',
      'pt': 'Registro longitudinal. O IMC é exibido apenas como cálculo kg/m².',
    },
    'Notas de esta evaluación (opcional)': {
      'en': 'Assessment notes (optional)',
      'pt': 'Notas desta avaliação (opcional)',
    },
    'Guardar evaluación': {'en': 'Save assessment', 'pt': 'Salvar avaliação'},
    'Todavía no hay mediciones registradas.': {
      'en': 'No measurements recorded yet.',
      'pt': 'Ainda não há medições registradas.',
    },
    'Eliminar medición': {'en': 'Delete measurement', 'pt': 'Excluir medição'},
    'Historial de planes': {'en': 'Plan history', 'pt': 'Histórico de planos'},
    'Guarda el paciente para ver su historial.': {
      'en': 'Save the patient to view plan history.',
      'pt': 'Salve o paciente para ver o histórico.',
    },
    'Este paciente todavía no tiene planes.': {
      'en': 'This patient does not have plans yet.',
      'pt': 'Este paciente ainda não tem planos.',
    },
    'Sin fecha': {'en': 'No date', 'pt': 'Sem data'},
    'El nombre es obligatorio.': {
      'en': 'Name is required.',
      'pt': 'O nome é obrigatório.',
    },
    'Usa fecha AAAA-MM-DD.': {
      'en': 'Use date YYYY-MM-DD.',
      'pt': 'Use data AAAA-MM-DD.',
    },
    'El paciente ya no existe.': {
      'en': 'The patient no longer exists.',
      'pt': 'O paciente não existe mais.',
    },
    'Paciente creado.': {'en': 'Patient created.', 'pt': 'Paciente criado.'},
    'Paciente actualizado.': {
      'en': 'Patient updated.',
      'pt': 'Paciente atualizado.',
    },
    'Guarda primero la ficha del paciente.': {
      'en': 'Save the patient profile first.',
      'pt': 'Salve primeiro a ficha do paciente.',
    },
    'Ingresa al menos una medición.': {
      'en': 'Enter at least one measurement.',
      'pt': 'Insira pelo menos uma medição.',
    },
    'Evaluación guardada.': {
      'en': 'Assessment saved.',
      'pt': 'Avaliação salva.',
    },

    'Nueva receta': {'en': 'New recipe', 'pt': 'Nova receita'},
    'Todavía no hay recetas.': {
      'en': 'There are no recipes yet.',
      'pt': 'Ainda não há receitas.',
    },
    'Receta': {'en': 'Recipe', 'pt': 'Receita'},
    'Nombre de la receta': {'en': 'Recipe name', 'pt': 'Nome da receita'},
    'Ej.: Omelette proteico': {
      'en': 'E.g. Protein omelet',
      'pt': 'Ex.: Omelete proteico',
    },
    'Descripción (opcional)': {
      'en': 'Description (optional)',
      'pt': 'Descrição (opcional)',
    },
    'Porciones que rinde': {
      'en': 'Servings yielded',
      'pt': 'Porções que rende',
    },
    'Rendimiento final g (opcional)': {
      'en': 'Final yield g (optional)',
      'pt': 'Rendimento final g (opcional)',
    },
    'Preparación / indicaciones (opcional)': {
      'en': 'Preparation / instructions (optional)',
      'pt': 'Preparo / orientações (opcional)',
    },
    'Guardar receta': {'en': 'Save recipe', 'pt': 'Salvar receita'},
    'Guardar cambios': {'en': 'Save changes', 'pt': 'Salvar alterações'},
    'Duplicar': {'en': 'Duplicate', 'pt': 'Duplicar'},
    'Agregar ingredientes': {
      'en': 'Add ingredients',
      'pt': 'Adicionar ingredientes',
    },
    'Ej.: huevo, leche, avena': {
      'en': 'E.g. egg, milk, oats',
      'pt': 'Ex.: ovo, leite, aveia',
    },
    'Busca en tu biblioteca y en el catálogo USDA.': {
      'en': 'Search your library and the USDA catalog.',
      'pt': 'Busque na sua biblioteca e no catálogo USDA.',
    },
    'Todavía no agregaste ingredientes.': {
      'en': 'No ingredients added yet.',
      'pt': 'Você ainda não adicionou ingredientes.',
    },
    'Eliminar ingrediente': {
      'en': 'Delete ingredient',
      'pt': 'Excluir ingrediente',
    },
    'Nutrición calculada': {
      'en': 'Calculated nutrition',
      'pt': 'Nutrição calculada',
    },
    'Define un número de porciones válido.': {
      'en': 'Enter a valid number of servings.',
      'pt': 'Defina um número válido de porções.',
    },
    'La cantidad debe ser mayor que cero.': {
      'en': 'Amount must be greater than zero.',
      'pt': 'A quantidade deve ser maior que zero.',
    },
    'Ingrediente agregado.': {
      'en': 'Ingredient added.',
      'pt': 'Ingrediente adicionado.',
    },
    'Escribe un nombre para la receta.': {
      'en': 'Enter a recipe name.',
      'pt': 'Digite um nome para a receita.',
    },
    'Agrega al menos un ingrediente.': {
      'en': 'Add at least one ingredient.',
      'pt': 'Adicione pelo menos um ingrediente.',
    },
    'La receta ya no existe.': {
      'en': 'The recipe no longer exists.',
      'pt': 'A receita não existe mais.',
    },
    'Receta creada.': {'en': 'Recipe created.', 'pt': 'Receita criada.'},
    'Receta actualizada.': {
      'en': 'Recipe updated.',
      'pt': 'Receita atualizada.',
    },
    'Receta duplicada.': {
      'en': 'Recipe duplicated.',
      'pt': 'Receita duplicada.',
    },
    'Eliminar receta': {'en': 'Delete recipe', 'pt': 'Excluir receita'},
    'La receta se eliminará si todavía no está utilizada en un plan.': {
      'en': 'The recipe will be deleted if it is not used in a plan.',
      'pt':
          'A receita será excluída se ainda não estiver sendo usada em um plano.',
    },
    'Receta eliminada.': {'en': 'Recipe deleted.', 'pt': 'Receita excluída.'},

    'Catálogo + biblioteca profesional': {
      'en': 'Catalog + professional library',
      'pt': 'Catálogo + biblioteca profissional',
    },
    'Base profesional activa': {
      'en': 'Professional database active',
      'pt': 'Base profissional ativa',
    },
    'Base profesional no disponible': {
      'en': 'Professional database unavailable',
      'pt': 'Base profissional indisponível',
    },
    'Catálogo USDA no disponible': {
      'en': 'USDA catalog unavailable',
      'pt': 'Catálogo USDA indisponível',
    },
    'Escribe el nombre del paciente.': {
      'en': 'Enter the patient name.',
      'pt': 'Digite o nome do paciente.',
    },
    'Paciente guardado.': {'en': 'Patient saved.', 'pt': 'Paciente salvo.'},
    'Escribe el nombre del alimento.': {
      'en': 'Enter the food name.',
      'pt': 'Digite o nome do alimento.',
    },
    'Alimento guardado en tu biblioteca.': {
      'en': 'Food saved to your library.',
      'pt': 'Alimento salvo na sua biblioteca.',
    },
    'Alimento USDA seleccionado. Se congelará al agregarlo al plan.': {
      'en':
          'USDA food selected. A local snapshot will be created when added to the plan.',
      'pt':
          'Alimento USDA selecionado. Um snapshot local será criado ao adicioná-lo ao plano.',
    },
    'Alimento de tu biblioteca seleccionado.': {
      'en': 'Food from your library selected.',
      'pt': 'Alimento da sua biblioteca selecionado.',
    },
    'Selecciona un paciente.': {
      'en': 'Select a patient.',
      'pt': 'Selecione um paciente.',
    },
    'Busca y selecciona un alimento.': {
      'en': 'Search and select a food.',
      'pt': 'Busque e selecione um alimento.',
    },
    'Plan guardado. El alimento USDA quedó snapshotteado.': {
      'en': 'Plan saved. The USDA food was stored as a local snapshot.',
      'pt': 'Plano salvo. O alimento USDA foi armazenado como snapshot local.',
    },
    'Plan guardado desde tu biblioteca.': {
      'en': 'Plan saved from your library.',
      'pt': 'Plano salvo a partir da sua biblioteca.',
    },
    'Ocurrió un error. Revisa el diagnóstico superior.': {
      'en': 'An error occurred. Review the diagnostic above.',
      'pt': 'Ocorreu um erro. Revise o diagnóstico acima.',
    },
    'Meta kcal': {'en': 'kcal target', 'pt': 'Meta kcal'},
    'Meta proteína g': {'en': 'Protein target g', 'pt': 'Meta de proteína g'},
    'Guardar paciente': {'en': 'Save patient', 'pt': 'Salvar paciente'},
    'Alimento propio o de marca': {
      'en': 'Custom or branded food',
      'pt': 'Alimento próprio ou de marca',
    },
    'Editable por el profesional': {
      'en': 'Editable by the professional',
      'pt': 'Editável pelo profissional',
    },
    'Nombre del alimento': {'en': 'Food name', 'pt': 'Nome do alimento'},
    'Marca (opcional)': {'en': 'Brand (optional)', 'pt': 'Marca (opcional)'},
    'Porción habitual (g)': {
      'en': 'Usual serving (g)',
      'pt': 'Porção habitual (g)',
    },
    'Medida casera (ej. 1 pote)': {
      'en': 'Household measure (e.g. 1 cup)',
      'pt': 'Medida caseira (ex. 1 pote)',
    },
    'Guardar en mi biblioteca': {
      'en': 'Save to my library',
      'pt': 'Salvar na minha biblioteca',
    },
    'Tu biblioteca primero · USDA después': {
      'en': 'Your library first · USDA second',
      'pt': 'Sua biblioteca primeiro · USDA depois',
    },
    'Ej.: leche, arroz, pollo, yogurt': {
      'en': 'E.g. milk, rice, chicken, yogurt',
      'pt': 'Ex.: leite, arroz, frango, iogurte',
    },
    'Mi biblioteca': {'en': 'My library', 'pt': 'Minha biblioteca'},
    'No se encontraron alimentos para esta búsqueda.': {
      'en': 'No foods were found for this search.',
      'pt': 'Nenhum alimento foi encontrado para esta busca.',
    },
    'Seleccionado': {'en': 'Selected', 'pt': 'Selecionado'},
    'Usar': {'en': 'Use', 'pt': 'Usar'},
    'Crear prueba de plan': {
      'en': 'Create test plan',
      'pt': 'Criar plano de teste',
    },
    'Día 1 · Desayuno': {
      'en': 'Day 1 · Breakfast',
      'pt': 'Dia 1 · Café da manhã',
    },
    'Alimento seleccionado': {
      'en': 'Selected food',
      'pt': 'Alimento selecionado',
    },
    'Busca un alimento arriba y pulsa “Usar”': {
      'en': 'Search for a food above and press “Use”',
      'pt': 'Busque um alimento acima e pressione “Usar”',
    },
    'Al agregarlo, Nutrikuaa guardará un snapshot con fuente, FDC ID y release.': {
      'en':
          'When added, Nutrikuaa will save a snapshot with source, FDC ID and release.',
      'pt':
          'Ao adicioná-lo, Nutrikuaa salvará um snapshot com fonte, FDC ID e release.',
    },
    'Guardar y calcular plan': {
      'en': 'Save and calculate plan',
      'pt': 'Salvar e calcular plano',
    },
    'Selecciona un alimento de tu biblioteca o de USDA y crea el plan para ver el resultado.': {
      'en':
          'Select a food from your library or USDA and create the plan to see the result.',
      'pt':
          'Selecione um alimento da sua biblioteca ou USDA e crie o plano para ver o resultado.',
    },

    'Identidad profesional': {
      'en': 'Professional identity',
      'pt': 'Identidade profissional',
    },
    'Estos datos quedan guardados localmente y aparecerán en tus documentos.': {
      'en':
          'These details are stored locally and will appear in your documents.',
      'pt':
          'Esses dados ficam armazenados localmente e aparecerão nos seus documentos.',
    },
    'Nombre profesional': {
      'en': 'Professional name',
      'pt': 'Nome profissional',
    },
    'Título / credencial': {
      'en': 'Title / credential',
      'pt': 'Título / credencial',
    },
    'Registro / matrícula profesional': {
      'en': 'Professional registration',
      'pt': 'Registro profissional',
    },
    'Consultorio / marca profesional': {
      'en': 'Practice / professional brand',
      'pt': 'Consultório / marca profissional',
    },
    'Pie del documento (opcional)': {
      'en': 'Document footer (optional)',
      'pt': 'Rodapé do documento (opcional)',
    },
    'Ej.: Consultas con cita previa': {
      'en': 'E.g. By appointment',
      'pt': 'Ex.: Consultas com agendamento',
    },
    'Guardar identidad': {'en': 'Save identity', 'pt': 'Salvar identidade'},
    'Logo profesional': {'en': 'Professional logo', 'pt': 'Logo profissional'},
    'Logo Nutrikuaa': {'en': 'Nutrikuaa logo', 'pt': 'Logo Nutrikuaa'},
    'Logo personalizado': {'en': 'Custom logo', 'pt': 'Logo personalizado'},
    'Se usa como respaldo mientras no cargues uno propio.': {
      'en': 'Used as fallback until you upload your own.',
      'pt': 'Usado como padrão até você carregar o seu.',
    },
    'Cambiar logo': {'en': 'Change logo', 'pt': 'Alterar logo'},
    'Cargar logo': {'en': 'Upload logo', 'pt': 'Carregar logo'},
    'Usar logo Nutrikuaa': {
      'en': 'Use Nutrikuaa logo',
      'pt': 'Usar logo Nutrikuaa',
    },
    'Generar plan para el paciente': {
      'en': 'Generate patient plan',
      'pt': 'Gerar plano para o paciente',
    },
    'Plan / semana': {'en': 'Plan / week', 'pt': 'Plano / semana'},
    'Mostrar resumen nutricional diario': {
      'en': 'Show daily nutrition summary',
      'pt': 'Mostrar resumo nutricional diário',
    },
    'Incluir preparación de recetas': {
      'en': 'Include recipe preparation',
      'pt': 'Incluir preparo das receitas',
    },
    'Generar vista previa PDF': {
      'en': 'Generate PDF preview',
      'pt': 'Gerar prévia do PDF',
    },
    'Este paciente todavía no tiene planes para exportar.': {
      'en': 'This patient does not have plans to export yet.',
      'pt': 'Este paciente ainda não tem planos para exportar.',
    },
    'El archivo está vacío.': {
      'en': 'The file is empty.',
      'pt': 'O arquivo está vazio.',
    },
    'El logo debe pesar menos de 2 MB.': {
      'en': 'The logo must be smaller than 2 MB.',
      'pt': 'O logo deve ter menos de 2 MB.',
    },
    'Usa un archivo PNG o JPG válido.': {
      'en': 'Use a valid PNG or JPG file.',
      'pt': 'Use um arquivo PNG ou JPG válido.',
    },
    'Logo profesional guardado.': {
      'en': 'Professional logo saved.',
      'pt': 'Logo profissional salvo.',
    },
    'Se usará el logo de Nutrikuaa.': {
      'en': 'The Nutrikuaa logo will be used.',
      'pt': 'O logo Nutrikuaa será usado.',
    },
    'Identidad profesional guardada.': {
      'en': 'Professional identity saved.',
      'pt': 'Identidade profissional salva.',
    },
    'Selecciona un paciente con un plan.': {
      'en': 'Select a patient with a plan.',
      'pt': 'Selecione um paciente com um plano.',
    },
    'PDF generado.': {'en': 'PDF generated.', 'pt': 'PDF gerado.'},

    'Región y unidades': {'en': 'Region and units', 'pt': 'Região e unidades'},
    'Idioma': {'en': 'Language', 'pt': 'Idioma'},
    'País (código ISO)': {
      'en': 'Country (ISO code)',
      'pt': 'País (código ISO)',
    },
    'Sistema de unidades': {'en': 'Unit system', 'pt': 'Sistema de unidades'},
    'Métrico (g, kg, cm)': {
      'en': 'Metric (g, kg, cm)',
      'pt': 'Métrico (g, kg, cm)',
    },
    'Imperial (oz, lb, in)': {
      'en': 'Imperial (oz, lb, in)',
      'pt': 'Imperial (oz, lb, in)',
    },
    'Guardar configuración': {
      'en': 'Save settings',
      'pt': 'Salvar configurações',
    },
    'Backup y restauración': {
      'en': 'Backup and restore',
      'pt': 'Backup e restauração',
    },
    'Crear backup .nutrikuaa': {
      'en': 'Create .nutrikuaa backup',
      'pt': 'Criar backup .nutrikuaa',
    },
    'Restaurar backup': {'en': 'Restore backup', 'pt': 'Restaurar backup'},
    'Configuración guardada.': {
      'en': 'Settings saved.',
      'pt': 'Configurações salvas.',
    },
    'No se pudo generar el respaldo cifrado.': {
      'en': 'Could not create the encrypted backup.',
      'pt': 'Não foi possível criar o backup criptografado.',
    },
    'No se pudo desbloquear el respaldo. Verifica la contraseña o el archivo. No se modificaron tus datos.': {
      'en': 'Could not unlock the backup. Check its password or file. Your data was not modified.',
      'pt': 'Não foi possível desbloquear o backup. Verifique a senha ou o arquivo. Seus dados não foram alterados.',
    },
    'No se pudo comprobar el respaldo. No se modificaron tus datos.': {
      'en': 'Could not verify the backup. Your data was not modified.',
      'pt': 'Não foi possível verificar o backup. Seus dados não foram alterados.',
    },
    'No se pudo completar la restauración. Comprueba tus datos antes de volver a intentarlo.': {
      'en': 'Could not complete the restore. Check your data before trying again.',
      'pt': 'Não foi possível concluir a restauração. Verifique seus dados antes de tentar novamente.',
    },
    'Backup generado.': {'en': 'Backup created.', 'pt': 'Backup criado.'},
    'Restaurar': {'en': 'Restore', 'pt': 'Restaurar'},
    'Cifrar backup con contraseña': {
      'en': 'Encrypt backup with password',
      'pt': 'Criptografar backup com senha',
    },
    'Contraseña del backup': {'en': 'Backup password', 'pt': 'Senha do backup'},
    'Confirmar contraseña': {'en': 'Confirm password', 'pt': 'Confirmar senha'},
    'La contraseña debe tener al menos 8 caracteres.': {
      'en': 'Password must be at least 8 characters.',
      'pt': 'A senha deve ter pelo menos 8 caracteres.',
    },
    'Las contraseñas no coinciden.': {
      'en': 'Passwords do not match.',
      'pt': 'As senhas não coincidem.',
    },
    'Este backup está cifrado. Ingresa la contraseña.': {
      'en': 'This backup is encrypted. Enter the password.',
      'pt': 'Este backup está criptografado. Digite a senha.',
    },
    'Desbloquear': {'en': 'Unlock', 'pt': 'Desbloquear'},
  };
}
