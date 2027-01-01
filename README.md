<p align="center"><img src="marca/logo.png" alt="Aprumo" height="120"></p>

Aprumo é um app Android para pôr a vida no prumo: treino, tarefas, metas e finanças num lugar só. Funciona sem internet e sem cadastro. Seus dados ficam no seu aparelho.

## O que ele faz

- **Treino:** calistenia, academia, corrida e mobilidade, no dia que você quiser. Um boneco animado mostra cada exercício, e as cargas se ajustam ao que você conseguiu fazer.
- **Corrida com GPS:** distância, ritmo e percurso, com a tela apagada.
- **Evolução:** recordes, peso, medidas, fotos, níveis e recompensas.
- **Tarefas e metas:** do dia, que se repetem, ou parte de algo maior.
- **Finanças:** contas, cartões, parcelas, contas fixas e empréstimos, com a previsão de cada mês.

## Instalar

Baixe o arquivo `.apk` da [última versão](../../releases/latest) e abra no celular. O Android vai pedir permissão para instalar fora da Play Store. Depois disso, o app procura versões novas uma vez por dia.

## Privacidade

O app não tem conta, anúncios nem coleta de dados. A única conexão que faz é com o GitHub, para saber se há versão nova. Dá para desligar no Perfil.

## Compilar

Precisa do [Flutter](https://docs.flutter.dev/get-started/install) 3.38 ou mais novo.

```
flutter pub get
flutter test
flutter build apk --release
```

## Aviso

As sugestões de treino não substituem um profissional. Se você tem alguma condição de saúde, converse com um médico antes de começar.
