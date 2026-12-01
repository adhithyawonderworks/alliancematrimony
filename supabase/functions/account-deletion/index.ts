import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': 'https://www.alliancematrimony.online',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
};

const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const deletionPageUrl = Deno.env.get('PUBLIC_DELETION_URL') ?? 'https://www.alliancematrimony.online/delete-account.html';
const resendApiKey = Deno.env.get('RESEND_API_KEY');
const fromEmail = Deno.env.get('DELETION_FROM_EMAIL') ?? 'Alliance Matrimony <no-reply@alliancematrimony.online>';
const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { autoRefreshToken: false, persistSession: false } });
const supportEmail = 'support@alliancematrimony.online';

type DeletionConversation = {
  id: string;
  participant_one: string;
  participant_two: string;
};

type DeletionMessage = {
  id: string;
  conversation_id: string;
  sender_id: string;
  content: string;
  created_at: string;
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function token() {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=/g, '');
}

async function hash(value: string) {
  const bytes = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return Array.from(new Uint8Array(bytes)).map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

async function sendVerificationEmail(email: string, confirmationUrl: string) {
  if (!resendApiKey) throw new Error('RESEND_API_KEY is not configured');
  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${resendApiKey}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      from: fromEmail,
      to: [email],
      subject: 'Confirm Alliance Matrimony account deletion',
      html: `<p>We received a request to delete your Alliance Matrimony account.</p><p><a href="${confirmationUrl}">Confirm your deletion request</a></p><p>After confirmation, support will process the request within 7 days. This link expires in 30 minutes. If you did not make this request, ignore this email.</p>`,
    }),
  });
  if (!response.ok) throw new Error(`Email delivery failed: ${await response.text()}`);
}

async function sendConfirmedDeletionEmail(requestId: string, email: string) {
  if (!resendApiKey) throw new Error('RESEND_API_KEY is not configured');
  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${resendApiKey}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      from: fromEmail,
      to: [supportEmail],
      subject: 'Confirmed account deletion request',
      text: `The account owner confirmed their deletion request. Please process it within 7 days.\nRequest ID: ${requestId}\nAccount email: ${email}`,
    }),
  });
  if (!response.ok) throw new Error(`Confirmation notification failed: ${await response.text()}`);
}

async function loadMessageHistory(userId: string) {
  const conversations: DeletionConversation[] = [];
  for (let offset = 0; ; offset += 1000) {
    const { data, error } = await admin
      .from('chat_conversations')
      .select('id, participant_one, participant_two')
      .or(`participant_one.eq.${userId},participant_two.eq.${userId}`)
      .order('created_at', { ascending: true })
      .order('id', { ascending: true })
      .range(offset, offset + 999);
    if (error) throw error;
    const rows = (data ?? []) as DeletionConversation[];
    conversations.push(...rows);
    if (rows.length < 1000) break;
  }

  const messages: DeletionMessage[] = [];
  const conversationIds = conversations.map((conversation) => conversation.id);
  for (let index = 0; index < conversationIds.length; index += 50) {
    const ids = conversationIds.slice(index, index + 50);
    for (let offset = 0; ; offset += 1000) {
      const { data: page, error: messageError } = await admin
        .from('chat_messages')
        .select('id, conversation_id, sender_id, content, created_at')
        .in('conversation_id', ids)
        .order('created_at', { ascending: true })
        .order('id', { ascending: true })
        .range(offset, offset + 999);
      if (messageError) throw messageError;
      const rows = (page ?? []) as DeletionMessage[];
      messages.push(...rows);
      if (rows.length < 1000) break;
    }
  }
  messages.sort((left, right) =>
    left.created_at.localeCompare(right.created_at) || left.id.localeCompare(right.id)
  );
  return { conversations, messages };
}

async function sendSupportDeletionEmail(details: {
  requestId: string;
  profileId: string;
  userId: string;
  email: string;
  phone: string;
  reason: string;
  conversations: DeletionConversation[];
  messages: DeletionMessage[];
}) {
  if (!resendApiKey) throw new Error('RESEND_API_KEY is not configured');

  const conversations = new Map(
    details.conversations.map((conversation) => [conversation.id, conversation] as const),
  );
  const history = details.messages.length === 0
    ? 'No messages found.'
    : details.messages.map((message) => {
      const conversation = conversations.get(message.conversation_id);
      const otherParticipant = conversation
        ? conversation.participant_one === details.userId
          ? conversation.participant_two
          : conversation.participant_one
        : 'unknown';
      const sender = message.sender_id === details.userId
        ? 'Account owner'
        : `Other participant (${otherParticipant})`;
      return `[${message.created_at}] Conversation ${message.conversation_id} — ${sender}\n${message.content}`;
    }).join('\n\n');

  const text = [
    'An account deletion request was submitted in the app. Email confirmation is pending.',
    `Request ID: ${details.requestId}`,
    `Profile ID: ${details.profileId}`,
    `User ID: ${details.userId}`,
    `Email: ${details.email}`,
    `Phone: ${details.phone || 'Not provided'}`,
    `Reason: ${details.reason || 'Not provided'}`,
    `Conversations: ${details.conversations.length}`,
    `Messages: ${details.messages.length}`,
    '',
    'Message history:',
    history,
  ].join('\n');

  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${resendApiKey}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      from: fromEmail,
      to: [supportEmail],
      subject: `Account deletion request - ${details.profileId}`,
      text,
    }),
  });
  if (!response.ok) throw new Error(`Support notification failed: ${await response.text()}`);
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json({ error: 'Method not allowed' }, 405);

  try {
    const body = await request.json();
    const action = body.action as string;

    if (action === 'request') {
      const email = String(body.email ?? '').trim().toLowerCase();
      if (!/^\S+@\S+\.\S+$/.test(email)) return json({ error: 'Enter a valid email address' }, 400);

      const isAppRequest = body.user_id !== undefined || body.profile_id !== undefined;
      let supportDetails: Omit<Parameters<typeof sendSupportDeletionEmail>[0], 'requestId'> | null = null;
      if (isAppRequest) {
        const authorization = request.headers.get('Authorization') ?? '';
        const accessToken = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
        if (!accessToken) return json({ error: 'Authentication required' }, 401);

        const { data: authData, error: authError } = await admin.auth.getUser(accessToken);
        const user = authData.user;
        if (authError || !user) return json({ error: 'Authentication required' }, 401);
        if (
          String(body.user_id ?? '') !== user.id ||
          (user.email ?? '').trim().toLowerCase() !== email
        ) {
          return json({ error: 'Account details do not match the signed-in user' }, 403);
        }

        const [profileResult, history] = await Promise.all([
          admin.from('matrimony_profiles')
            .select('profile_code, phone')
            .eq('user_id', user.id)
            .maybeSingle(),
          loadMessageHistory(user.id),
        ]);
        const { data: profile, error: profileError } = profileResult;
        if (profileError) throw profileError;
        const { conversations, messages } = history;
        supportDetails = {
          profileId: String(profile?.profile_code ?? '').trim() || user.id,
          userId: user.id,
          email,
          phone: String(profile?.phone ?? user.phone ?? '').trim(),
          reason: String(body.reason ?? '').trim().slice(0, 1000),
          conversations,
          messages,
        };
      }

      const since = new Date(Date.now() - 60 * 60 * 1000).toISOString();
      const { count, error: rateLimitError } = await admin
        .from('account_deletion_requests')
        .select('id', { count: 'exact', head: true })
        .eq('email', email)
        .gte('created_at', since);
      if (rateLimitError) throw rateLimitError;
      if ((count ?? 0) >= 3) return json({ error: 'Too many requests. Please try again later.' }, 429);

      const rawToken = token();
      const tokenHash = await hash(rawToken);
      const { data: deletionRequest, error } = await admin
        .from('account_deletion_requests')
        .insert({
          email,
          token_hash: tokenHash,
          expires_at: new Date(Date.now() + 30 * 60 * 1000).toISOString(),
        })
        .select('id')
        .single();
      if (error) throw error;

      const confirmationUrl = `${deletionPageUrl}?token=${encodeURIComponent(rawToken)}`;
      await Promise.all([
        sendVerificationEmail(email, confirmationUrl),
        ...(supportDetails ? [sendSupportDeletionEmail({
          ...supportDetails,
          requestId: deletionRequest.id,
        })] : []),
      ]);
      return json({
        message: 'Check your email for the confirmation link. After confirmation, your account will be deleted within 7 days.',
      });
    }

    if (action === 'confirm') {
      const rawToken = String(body.token ?? '');
      if (!rawToken) return json({ error: 'Missing confirmation token' }, 400);
      const tokenHash = await hash(rawToken);
      const { data: requestRow, error } = await admin
        .from('account_deletion_requests')
        .select('id, email, expires_at, confirmed_at, completed_at, confirmation_notified_at')
        .eq('token_hash', tokenHash)
        .maybeSingle();
      if (error) throw error;
      if (
        !requestRow ||
        requestRow.completed_at ||
        (!requestRow.confirmed_at && new Date(requestRow.expires_at) < new Date())
      ) {
        return json({ error: 'This deletion link is invalid or expired.' }, 400);
      }

      if (!requestRow.confirmed_at) {
        const { error: confirmationError } = await admin
          .from('account_deletion_requests')
          .update({ confirmed_at: new Date().toISOString() })
          .eq('id', requestRow.id)
          .is('confirmed_at', null);
        if (confirmationError) throw confirmationError;
      }
      if (!requestRow.confirmation_notified_at) {
        await sendConfirmedDeletionEmail(requestRow.id, requestRow.email);
        const { error: notificationError } = await admin
          .from('account_deletion_requests')
          .update({ confirmation_notified_at: new Date().toISOString() })
          .eq('id', requestRow.id);
        if (notificationError) throw notificationError;
      }
      return json({ message: 'Your request is confirmed. Support will process your account deletion within 7 days.' });
    }

    return json({ error: 'Unknown action' }, 400);
  } catch (error) {
    console.error(error);
    return json({ error: 'Unable to process the deletion request right now.' }, 500);
  }
});
