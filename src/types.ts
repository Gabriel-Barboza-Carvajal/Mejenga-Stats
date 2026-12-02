export type Player = { id: string; name: string; is_active: boolean; created_at: string }
export type Participant = { player_id: string; team: 'A' | 'B'; goals: number }
export type Match = { id: string; played_at: string; target_goals: number; created_at: string; participants: Participant[] }
export type PlayerStats = { player: Player; played: number; wins: number; losses: number; goals: number; winRate: number; average: number }
