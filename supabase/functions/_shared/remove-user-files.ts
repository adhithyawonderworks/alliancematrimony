import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2';

const buckets = ['profile-photos', 'identity-documents', 'address-verification'];

export async function removeUserFiles(admin: SupabaseClient, userId: string) {
  for (const bucket of buckets) {
    const folders = [userId];
    const paths: string[] = [];
    while (folders.length > 0) {
      const folder = folders.pop()!;
      for (let offset = 0; ; offset += 1000) {
        const { data, error } = await admin.storage.from(bucket).list(folder, {
          limit: 1000,
          offset,
          sortBy: { column: 'name', order: 'asc' },
        });
        if (error) throw error;
        if (!data) throw new Error('Storage listing returned no data');
        for (const entry of data) {
          const path = `${folder}/${entry.name}`;
          if (entry.id === null) folders.push(path);
          else paths.push(path);
        }
        if (data.length < 1000) break;
      }
    }
    for (let index = 0; index < paths.length; index += 100) {
      const { error } = await admin.storage.from(bucket).remove(paths.slice(index, index + 100));
      if (error) throw error;
    }
  }
}
