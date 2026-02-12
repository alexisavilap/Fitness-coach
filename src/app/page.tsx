import { Activity, Dumbbell, Heart, TrendingUp } from "lucide-react";

export default function Home() {
  return (
    <div className="flex min-h-screen flex-col items-center justify-center p-8">
      <main className="flex max-w-2xl flex-col items-center gap-8 text-center">
        <div className="flex items-center gap-3">
          <Dumbbell className="h-10 w-10 text-primary" />
          <h1 className="text-4xl font-bold tracking-tight">Fitness Coach</h1>
        </div>

        <p className="text-lg text-muted-foreground">
          Tu entrenador personal potenciado por IA. Registra entrenamientos,
          monitorea tu progreso y recibe recomendaciones personalizadas.
        </p>

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
          <div className="flex flex-col items-center gap-2 rounded-lg border p-6">
            <Activity className="h-8 w-8 text-chart-1" />
            <h2 className="font-semibold">Entrenamientos</h2>
            <p className="text-sm text-muted-foreground">
              Registra running, ciclismo, natación, fuerza y más.
            </p>
          </div>

          <div className="flex flex-col items-center gap-2 rounded-lg border p-6">
            <Heart className="h-8 w-8 text-chart-2" />
            <h2 className="font-semibold">Métricas</h2>
            <p className="text-sm text-muted-foreground">
              Peso, grasa corporal, músculo y más métricas de salud.
            </p>
          </div>

          <div className="flex flex-col items-center gap-2 rounded-lg border p-6">
            <TrendingUp className="h-8 w-8 text-chart-3" />
            <h2 className="font-semibold">Insights</h2>
            <p className="text-sm text-muted-foreground">
              Recomendaciones inteligentes basadas en tus datos.
            </p>
          </div>
        </div>
      </main>
    </div>
  );
}
