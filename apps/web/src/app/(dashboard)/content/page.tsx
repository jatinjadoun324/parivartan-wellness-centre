import { CreateContentItemForm } from "@/components/features/m4-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function ContentPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [exRes, recRes] = await Promise.all([
    supabase
      .from("exercise_library_items")
      .select("id, title, category, difficulty, status")
      .order("created_at", { ascending: false }),
    supabase
      .from("healthy_recipes")
      .select("id, title, prep_time_minutes, cook_time_minutes, status")
      .order("created_at", { ascending: false }),
  ]);

  const exercises = exRes.data ?? [];
  const recipes = recRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Content Library
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Curate Exercise &amp; Yoga guides and Healthy Recipes visible to members when published.
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Publish Library Item
        </h2>
        <CreateContentItemForm
          organizationId={session.organizationId}
          userId={session.userId}
        />
      </section>

      <div className="grid gap-6 md:grid-cols-2">
        <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
          <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
            Exercise &amp; Yoga ({exercises.length})
          </h2>
          <ul className="divide-y divide-parivartan-border text-sm">
            {exercises.map((item) => (
              <li key={item.id} className="flex items-center justify-between py-2.5">
                <span className="font-medium text-parivartan-charcoal">{item.title}</span>
                <span className="text-xs text-parivartan-muted">
                  {item.category} • {item.status}
                </span>
              </li>
            ))}
          </ul>
        </section>

        <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
          <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
            Healthy Recipes ({recipes.length})
          </h2>
          <ul className="divide-y divide-parivartan-border text-sm">
            {recipes.map((recipe) => (
              <li key={recipe.id} className="flex items-center justify-between py-2.5">
                <span className="font-medium text-parivartan-charcoal">{recipe.title}</span>
                <span className="text-xs text-parivartan-muted">{recipe.status}</span>
              </li>
            ))}
          </ul>
        </section>
      </div>
    </div>
  );
}
