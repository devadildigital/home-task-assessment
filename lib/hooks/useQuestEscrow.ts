"use client";

import { useCallback, useEffect, useState, useMemo } from "react";
import {
  useAccount,
  usePublicClient,
  useReadContract,
  useWriteContract,
  useWaitForTransactionReceipt,
} from "wagmi";
import { parseEther, zeroAddress } from "viem";
import { QUEST_ESCROW_ADDRESS } from "@/lib/contracts/addresses";
import { questEscrowAbi, QUEST_STATUS_LABELS } from "@/lib/contracts/questEscrowAbi";

type QuestTuple = readonly [
  `0x${string}`,
  `0x${string}`,
  string,
  string,
  bigint,
  `0x${string}`,
  bigint,
  bigint,
  bigint,
  number,
  string,
];

export type QuestView = {
  id: bigint;
  poster: string;
  worker: string;
  title: string;
  description: string;
  reward: bigint;
  token: string;
  acceptDeadline: bigint;
  reviewPeriod: bigint;
  reviewDeadline: bigint;
  status: number;
  statusLabel: (typeof QUEST_STATUS_LABELS)[number];
  deliverableUri: string;
  isEth: boolean;
};

export function useQuestCount() {
  return useReadContract({
    address: QUEST_ESCROW_ADDRESS,
    abi: questEscrowAbi,
    functionName: "questCount",
  });
}

export function useQuest(questId: bigint | undefined) {
  const { data, refetch, isLoading } = useReadContract({
    address: QUEST_ESCROW_ADDRESS,
    abi: questEscrowAbi,
    functionName: "getQuest",
    args: questId !== undefined ? [questId] : undefined,
    query: { enabled: questId !== undefined },
  });

  const quest = useMemo(() => {
    if (!data || questId === undefined) return null;

    const row = data as any;
    return {
      id: questId,
      poster: row.poster,
      worker: row.worker,
      title: row.title,
      description: row.description,
      reward: row.reward,
      token: row.token,
      acceptDeadline: row.acceptDeadline,
      reviewPeriod: row.reviewPeriod,
      reviewDeadline: row.reviewDeadline,
      status: row.status,
      statusLabel: QUEST_STATUS_LABELS[row.status] ?? "Open",
      deliverableUri: row.deliverableUri,
      isEth: row.token?.toLowerCase() === zeroAddress.toLowerCase(),
    };
  }, [data, questId]);

  return { quest, refetch, isLoading };
}

export function useQuestList() {
  const { data: count } = useQuestCount();
  const publicClient = usePublicClient();
  const [quests, setQuests] = useState<QuestView[]>([]);
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    const total = count as bigint | undefined;
    if (!publicClient || !total || total === 0n) {
      setQuests([]);
      return;
    }
    setLoading(true);
    try {
      const items: QuestView[] = [];
      for (let id = 1n; id <= total; id++) {
        const data = (await publicClient.readContract({
          address: QUEST_ESCROW_ADDRESS,
          abi: questEscrowAbi,
          functionName: "getQuest",
          args: [id],
        })) as any;
        items.push({
          id,
          poster: data.poster,
          worker: data.worker,
          title: data.title,
          description: data.description,
          reward: data.reward,
          token: data.token,
          acceptDeadline: data.acceptDeadline,
          reviewPeriod: data.reviewPeriod,
          reviewDeadline: data.reviewDeadline,
          status: data.status,
          statusLabel: QUEST_STATUS_LABELS[data.status] ?? "Open",
          deliverableUri: data.deliverableUri,
          isEth: data.token?.toLowerCase() === zeroAddress,
        });
      }
      setQuests(items.reverse());
    } finally {
      setLoading(false);
    }
  }, [publicClient, count]);

  useEffect(() => {
    refresh();
  }, [refresh]);

  return { quests, loading, refresh };
}

/** Implement write helpers with useWriteContract + useWaitForTransactionReceipt. */
export function useCreateQuest() {
  const { isConnected } = useAccount();
  const { writeContractAsync, isPending } = useWriteContract();
  const [hash, setHash] = useState<string | undefined>(undefined);
  const receipt = useWaitForTransactionReceipt({ hash: hash as `0x${string}` | undefined });

  const createEthQuest = async (_input: {
    title: string;
    description: string;
    rewardEth: string;
    acceptDeadline: Date;
    reviewPeriodHours: number;
  }) => {
    if (!isConnected) throw new Error("Connect MetaMask or another Web3 wallet first");
    
    const reward = parseEther(_input.rewardEth);
    const acceptDeadline = Math.floor(_input.acceptDeadline.getTime() / 1000);
    const reviewPeriod = _input.reviewPeriodHours * 3600;

    const txHash = await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "createQuest",
      args: [
        _input.title,
        _input.description,
        reward,
        acceptDeadline,
        reviewPeriod,
        zeroAddress,
      ],
      value: reward,
    });

    setHash(txHash);
  };

  return { createEthQuest, isPending };
}

export function useQuestActions(questId: bigint) {
  const { writeContractAsync, isPending } = useWriteContract();

  const accept = async () => {
    await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "acceptQuest",
      args: [questId],
    });
  };
  const submit = async (_deliverableUri: string) => {
    await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "submitWork",
      args: [questId, _deliverableUri],
    });
  };
  const approve = async () => {
    await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "approveAndPay",
      args: [questId],
    });
  };
  const claimTimeout = async () => {
    await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "claimTimeoutPayout",
      args: [questId],
    });
  };
  const cancel = async () => {
    await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "cancelQuest",
      args: [questId],
    });
  };
  const refund = async () => {
    await writeContractAsync({
      address: QUEST_ESCROW_ADDRESS,
      abi: questEscrowAbi,
      functionName: "refundPoster",
      args: [questId],
    });
  };

  return { accept, submit, approve, claimTimeout, cancel, refund, isPending };
}
