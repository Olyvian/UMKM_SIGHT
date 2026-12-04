import { redirect } from "next/navigation";
import { Sidebar } from "@/components/sidebar";
import { createClient } from "@/lib/supabase/server";

export default async function PanelLayout({ children }: { children: React.ReactNode }) {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) redirect("/login");

  const { data: profile } = await supabase
    .from("profiles")
    .select("name, role")
    .eq("id", user.id)
    .single();

  if (profile?.role !== "ADMIN") redirect("/akses-ditolak");

  return (
    <div className="min-h-screen bg-bg">
      <Sidebar name={profile.name} />
      <main className="ml-[232px] min-h-screen px-8 py-7">{children}</main>
    </div>
  );
}
